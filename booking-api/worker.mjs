import clinic from './clinic.mjs';
const roles = ['doctor', 'nurse', 'caregiver', 'patient', 'other'];
const enc = new TextEncoder();

async function mac(secret, data) {
  const key = await crypto.subtle.importKey('raw', enc.encode(secret), {name:'HMAC',hash:'SHA-256'}, false, ['sign']);
  return Array.from(new Uint8Array(await crypto.subtle.sign('HMAC', key, enc.encode(data))), x => x.toString(16).padStart(2,'0')).join('');
}

async function send(env, email, subject, text, key) {
  const result = await fetch('https://api.resend.com/emails', {
    method:'POST',
    headers:{Authorization:'Bearer '+env.RESEND_API_KEY,'Content-Type':'application/json','Idempotency-Key':key},
    body:JSON.stringify({from:env.EMAIL_FROM,to:[email],subject,text}),
    signal:AbortSignal.timeout(6000)
  });
  return result.ok;
}

export function createWorker(deliver = send) {
  return {async fetch(req, env) {
    const path = new URL(req.url).pathname;
    const origin = req.headers.get('Origin');
    const headers = {'Content-Type':'application/json','Cache-Control':'no-store','Vary':'Origin'};
    const reply = (status, data) => new Response(JSON.stringify(data), {status,headers});
    if (origin) {
      if (!(env.ALLOWED_ORIGINS || '').split(',').map(x=>x.trim()).includes(origin)) return reply(403,{message:'This preview is not authorized.'});
      headers['Access-Control-Allow-Origin'] = origin;
      headers['Access-Control-Allow-Headers'] = 'Content-Type, Authorization';
      headers['Access-Control-Allow-Methods'] = 'GET, POST, OPTIONS';
    }
    if (req.method === 'OPTIONS') return new Response(null,{status:204,headers});
    try {
      const allow = (env.TEST_EMAILS || '').toLowerCase().split(',').map(x=>x.trim()).filter(Boolean);
      if (path !== '/v1/clinic' && (!allow.length || (env.CODE_SECRET || '').length < 32)) return reply(503,{message:'The private test has not been configured.'});
      const now = Math.floor(Date.now()/1000);
      const p = (q,...args)=>env.DB.prepare(q).bind(...args);
      if (req.method === 'GET' && path === '/v1/slots') {
        const result = await p("SELECT s.id,s.starts FROM slots s WHERE s.open=1 AND s.starts>? AND NOT EXISTS (SELECT 1 FROM bookings b WHERE b.slot=s.id AND b.status IN ('pending','confirmed')) ORDER BY s.starts LIMIT 25",new Date().toISOString()).all();
        return reply(200,{slots:result.results});
      }
      if (req.method !== 'POST') return reply(404,{message:'Not found.'});
      if (!(req.headers.get('Content-Type') || '').startsWith('application/json')) return reply(415,{message:'JSON required.'});
      const reader = req.body?.getReader();
      if (!reader) return reply(400,{message:'Invalid request.'});
      let raw = '', total = 0;
      const decoder = new TextDecoder();
      for (;;) {
        const {done,value} = await reader.read();
        if (done) break;
        total += value.length;
        if (total > 2048) {
          await reader.cancel();
          return reply(413,{message:'Request is too large.'});
        }
        raw += decoder.decode(value,{stream:true});
      }
      let input;
      try {input=JSON.parse(raw+decoder.decode());} catch {return reply(400,{message:'Invalid request.'});}
      if (!input || typeof input !== 'object' || Array.isArray(input)) return reply(400,{message:'Invalid request.'});
      if (path === '/v1/clinic') return clinic(req,env,reply,input);
      if (path === '/v1/start') {
        const email = typeof input.email === 'string' ? input.email.trim().toLowerCase() : '';
        const {purpose,value} = input;
        if (email.length>254 || !/^[^\s@<>]+@[^\s@<>]+\.[^\s@<>]+$/.test(email) || typeof value !== 'string' || value.length>80) return reply(400,{message:'Enter a valid email and selection.'});
        if (!allow.includes(email)) return reply(403,{message:'Use an email invited to the private test.'});
        if (purpose === 'booking') {
          if (!(await p("SELECT id FROM slots WHERE id=? AND open=1 AND starts>? AND NOT EXISTS (SELECT 1 FROM bookings WHERE slot=? AND status IN ('pending','confirmed'))",value,new Date().toISOString(),value).first())) return reply(409,{message:'That time is unavailable. Choose another.'});
        } else if (purpose !== 'access' || !roles.includes(value)) return reply(400,{message:'Choose a valid role.'});
        const id = crypto.randomUUID();
        let n;
        do {n=crypto.getRandomValues(new Uint32Array(1))[0];} while(n>=4200000000);
        const code=(n%100000000).toString().padStart(8,'0');
        const sig=await mac(env.CODE_SECRET,id+':'+code);
        await p('DELETE FROM challenges WHERE issued<?',now-172800).run();
        const saved = await p(`INSERT INTO challenges(id,email,purpose,value,code_mac,issued,expires)
          SELECT ?,?,?,?,?,?,? WHERE (SELECT count(*) FROM challenges WHERE email=? AND issued>?)<3
          AND (SELECT count(*) FROM challenges WHERE issued>=?)<60`,
          id,email,purpose,value,sig,now,now+600,email,now-3600,Math.floor(now/86400)*86400).run();
        if (!saved.meta.changes) return reply(429,{message:'Email limit reached. Please try later.'});
        if (!await deliver(env,email,'Your ConnectWell Nepal test code','Your verification code is '+code+'. It expires in 10 minutes. This message is for a private test and does not book medical care.','code-'+id)) {
          await p('UPDATE challenges SET expires=0 WHERE id=?',id).run();
          return reply(503,{message:'Email delivery is unavailable. Please try later.'});
        }
        return reply(201,{challenge:id});
      }
      if (path === '/v1/verify') {
        const {challenge,code} = input;
        if (typeof challenge!=='string' || !/^[0-9a-f-]{36}$/.test(challenge) || typeof code!=='string' || !/^\d{8}$/.test(code)) return reply(400,{message:'Enter the eight-digit code.'});
        const record = await p('SELECT purpose FROM challenges WHERE id=? AND expires>? AND attempts<5',challenge,now).first();
        const bad = {message:'Invalid or expired code. Request a new one if needed.'};
        if (!record) return reply(400,bad);
        const sig=await mac(env.CODE_SECRET,challenge+':'+code);
        const where='id=? AND expires>? AND attempts<5 AND code_mac=?';
        const insert=record.purpose==='booking'
          ? p(`INSERT OR IGNORE INTO bookings SELECT c.id,c.email,c.value,'pending',? FROM challenges c
             JOIN slots s ON s.id=c.value AND s.open=1 AND s.starts>? WHERE c.${where}`,now,new Date().toISOString(),challenge,now,sig)
          : p(`INSERT INTO early_access SELECT email,value,? FROM challenges WHERE ${where}
             ON CONFLICT(email,role) DO UPDATE SET created=early_access.created`,now,challenge,now,sig);
        const [saved,used] = await env.DB.batch([insert,p(`UPDATE challenges SET expires=0 WHERE ${where}`,challenge,now,sig),p('UPDATE challenges SET attempts=attempts+1 WHERE id=? AND expires>? AND attempts<5',challenge,now)]);
        if (!used.meta.changes) return reply(400,bad);
        if (!saved.meta.changes) return reply(409,{message:'That time is unavailable. Choose another.'});
        return reply(201,{status:record.purpose==='booking'?'pending':'registered'});
      }
      if (path === '/v1/staff/decision') {
        const presented = req.headers.get('Authorization') || '';
        if ((env.STAFF_KEY || '').length<32 || presented.length>200 ||
            !crypto.subtle.timingSafeEqual) return reply(403,{message:'Staff access required.'});
        const a=enc.encode(presented),b=enc.encode('Bearer '+env.STAFF_KEY);
        if (a.length!==b.length || !crypto.subtle.timingSafeEqual(a,b)) return reply(403,{message:'Staff access required.'});
        const {id,action}=input;
        if (typeof id!=='string'||!/^[0-9a-f-]{36}$/.test(id)||!['confirmed','declined'].includes(action)) return reply(400,{message:'Invalid staff decision.'});
        const record=await p("UPDATE bookings SET status=? WHERE id=? AND (status='pending' OR status=?) RETURNING email",action,id,action).first();
        if (!record) return reply(409,{message:'Request no longer pending.'});
        const emailed=await deliver(env,record.email,'ConnectWell Nepal test request update','Your test request was '+action+'. This is not a real medical appointment.','decision-'+id+'-'+action);
        return reply(200,{status:action,emailed});
      }
      return reply(404,{message:'Not found.'});
    } catch {
      return reply(503,{message:'The test service is unavailable. Please try later.'});
    }
  }};
}

export default createWorker();
