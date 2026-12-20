// Separate Worker: no booking, authentication, email or patient endpoints.
const roles=new Set(['Student or patient','Parent or caregiver',
  'School or college representative','Clinician or care provider','Hospital or clinic representative','Other']);
const fieldOrder=['email','first','last','role'];
const validName=s=>typeof s==='string' && s.length<=80 &&
  /^[\p{L}\p{M}][\p{L}\p{M} .’'-]*$/u.test(s);
const validEmail=s=>typeof s==='string' && s.length<=254 &&
  /^[^\s@<>]+@[^\s@<>]+\.[^\s@<>]+$/.test(s) && !/\p{C}/u.test(s);
const encode=new TextEncoder();
const fixed=(value)=>encode.encode(value);
async function digest(secret,value){
  const key=await crypto.subtle.importKey('raw',fixed(secret),
    {name:'HMAC',hash:'SHA-256'},false,['sign']);
  return new Uint8Array(await crypto.subtle.sign('HMAC',key,fixed(value)));
}
async function equalToken(secret,header){
  if (typeof header!=='string' || !header.startsWith('Bearer ') || header.length>256) return false;
  const [a,b]=await Promise.all([digest(secret,header.slice(7)),digest(secret,secret)]);
  let different=0;
  for(let i=0;i<a.length;i++) different|=a[i]^b[i];
  return different===0;
}
async function parse(req){
  const reader=req.body?.getReader();
  if(!reader) return null;
  const decoder=new TextDecoder('utf-8',{fatal:true});
  let body='', bytes=0;
  try{
    for(;;){
      const {done,value}=await reader.read();
      if(done) break;
      bytes+=value.length;
      if(bytes>1024){await reader.cancel();return null;}
      body+=decoder.decode(value,{stream:true});
    }
    return JSON.parse(body+decoder.decode());
  }catch{return null;}
}
export default {
  async fetch(req,env){
    const url=new URL(req.url), path=url.pathname;
    const origin=req.headers.get('Origin');
    const headers={'Content-Type':'application/json; charset=utf-8','Cache-Control':'no-store','Vary':'Origin','X-Content-Type-Options':'nosniff'};
    const reply=(status,data)=>new Response(JSON.stringify(data),{status,headers});
    const fail=(status,message)=>reply(status,{ok:false,message});
    if(path!=='/v1/contact' && path!=='/v1/contact/admin')return fail(404,'Not found.');
    if(!env.CONTACT_DB || !env.CONTACT_ORIGIN || (env.CONTACT_RATE_SECRET||'').length<32
        || (env.CONTACT_ADMIN_TOKEN||'').length<32 || env.CONTACT_ADMIN_TOKEN===env.CONTACT_RATE_SECRET)
      return fail(503,'Contact submissions are not available.');
    const p=(q,...args)=>env.CONTACT_DB.prepare(q).bind(...args);
    try{
      if(path==='/v1/contact/admin'){
        // Read-only, non-browser endpoint. Token is not shared with the public site.
        if(origin || !await equalToken(env.CONTACT_ADMIN_TOKEN,req.headers.get('Authorization')))
          return fail(403,'Not authorized.');
        if(req.method!=='GET')return fail(405,'Method not allowed.');
        const before=url.searchParams.get('before');
        const cursor=before===null?Number.MAX_SAFE_INTEGER:Number(before);
        if(!Number.isSafeInteger(cursor) || cursor<1)return fail(400,'Invalid inquiry cursor.');
        const result=await p('SELECT id,first_name,last_name,email,role,created FROM contact_requests WHERE created>=? AND id<? ORDER BY id DESC LIMIT 101',Math.floor(Date.now()/1000)-30*86400,cursor).all();
        const page=result.results.slice(0,100);
        const nextBefore=result.results.length>100?page.at(-1).id:null;
        return reply(200,{ok:true,inquiries:page.map(({id,...row})=>row),nextBefore});
      }
      if(origin!==env.CONTACT_ORIGIN)return fail(403,'This site is not authorized.');
      headers['Access-Control-Allow-Origin']=origin;
      headers['Access-Control-Allow-Methods']='POST, OPTIONS';
      headers['Access-Control-Allow-Headers']='Content-Type';
      if(req.method==='OPTIONS')return new Response(null,{status:204,headers});
      if(req.method!=='POST')return fail(405,'Method not allowed.');
      if(!/^application\/json(?:\s*;|$)/i.test(req.headers.get('Content-Type')||''))
        return fail(415,'Send JSON.');
      const v=await parse(req);
      if(!v || typeof v!=='object' || Array.isArray(v) || Object.keys(v).sort().join(',')!==fieldOrder.join(','))
        return fail(400,'Enter your name, email and a role.');
      const first=typeof v.first==='string'?v.first.trim():'';
      const last=typeof v.last==='string'?v.last.trim():'';
      const email=typeof v.email==='string'?v.email.trim().toLowerCase():'';
      if(!validName(first) || !validName(last) || !validEmail(email) || !roles.has(v.role))
        return fail(400,'Enter a valid name, email and role.');
      const ip=req.headers.get('CF-Connecting-IP');
      if(!ip || ip.length>64 || !/^[0-9a-f:.]+$/i.test(ip))return fail(503,'Contact submissions are not available.');
      const now=Math.floor(Date.now()/1000), day=Math.floor(now/86400);
      const rateKey=Array.from(await digest(env.CONTACT_RATE_SECRET,'contact:'+day+':'+ip),x=>x.toString(16).padStart(2,'0')).join('');
      const saved=await p(`INSERT INTO contact_requests(first_name,last_name,email,role,created,day,rate_key)
        SELECT ?,?,?,?,?,?,? WHERE
          (SELECT count(*) FROM contact_requests WHERE rate_key=? AND created>?)<5 AND
          (SELECT count(*) FROM contact_requests WHERE day=?)<80
        ON CONFLICT(email,role,day) DO UPDATE SET created=contact_requests.created`,
        first,last,email,v.role,now,day,rateKey,rateKey,now-3600,day).run();
      if(!saved.meta.changes)return fail(429,'Too many inquiries right now. Please try again later.');
      return reply(202,{ok:true,message:'Your inquiry was saved.'});
    }catch{
      return fail(503,'We couldn’t save your inquiry. Please try again later.');
    }
  },
  async scheduled(_trigger,env){
    await env.CONTACT_DB.prepare('DELETE FROM contact_requests WHERE created<?')
      .bind(Math.floor(Date.now()/1000)-30*86400).run();
  }
};
