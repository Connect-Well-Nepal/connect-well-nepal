import { SignJWT, importPKCS8 } from 'jose';

const tokenUrl = 'https://oauth2.googleapis.com/token';
const tokenCache = new Map();

export async function serviceAccess(project, email, pem, fetcher = fetch) {
  const cacheKey = project + '/' + email;
  const old = tokenCache.get(cacheKey);
  if (old?.exp > Date.now() + 60_000) return old.token;
  const key = await importPKCS8(pem.replaceAll('\\n', '\n'), 'RS256');
  const assertion = await new SignJWT({scope:'https://www.googleapis.com/auth/datastore'})
    .setProtectedHeader({alg:'RS256'}).setIssuer(email).setAudience(tokenUrl)
    .setIssuedAt().setExpirationTime('5m').sign(key);
  const r = await fetcher(tokenUrl,{method:'POST',body:new URLSearchParams({
    grant_type:'urn:ietf:params:oauth:grant-type:jwt-bearer', assertion,
  }),signal:AbortSignal.timeout(7000)});
  if (!r.ok) throw Error('Firestore service authentication failed');
  const j = await r.json();
  if (typeof j.access_token !== 'string') throw Error('Firestore access token missing');
  tokenCache.set(cacheKey,{token:j.access_token,exp:Date.now()+j.expires_in*1000});
  return j.access_token;
}

const toFields = (object) => Object.fromEntries(Object.entries(object).filter(([,v])=>v!==undefined).map(([k,v])=>[k,encode(v)]));
function encode(v) {
  if (v===null) return {nullValue:null};
  if (v instanceof Date) return {timestampValue:v.toISOString()};
  if (typeof v==='string') return {stringValue:v};
  if (typeof v==='boolean') return {booleanValue:v};
  if (Number.isSafeInteger(v)) return {integerValue:String(v)};
  if (typeof v==='number' && Number.isFinite(v)) return {doubleValue:v};
  if (Array.isArray(v)) return {arrayValue:{values:v.map(encode)}};
  if (v && typeof v==='object') return {mapValue:{fields:toFields(v)}};
  throw new TypeError('Unsupported field');
}
const fromFields = (fields) => Object.fromEntries(Object.entries(fields||{}).map(([k,v])=>[k,decode(v)]));
function decode(v) {
  if ('nullValue' in v) return null;
  if ('integerValue' in v) return Number(v.integerValue);
  if ('timestampValue' in v) {
    const iso=v.timestampValue;
    return {toMillis:()=>Date.parse(iso),toJSON:()=>iso};
  }
  if ('arrayValue' in v) return (v.arrayValue.values||[]).map(decode);
  if ('mapValue' in v) return fromFields(v.mapValue.fields);
  return v.stringValue ?? v.booleanValue ?? v.doubleValue ?? null;
}

export function firestore(project, access, fetcher = fetch) {
  const root = 'projects/'+project+'/databases/(default)/documents';
  const url = 'https://firestore.googleapis.com/v1/'+root;
  async function api(path,body=null) {
    const r = await fetcher(url+path,{method:body===null?'GET':'POST',
      headers:{Authorization:'Bearer '+access,'Content-Type':'application/json'},
      ...(body===null?{}:{body:JSON.stringify(body)}),signal:AbortSignal.timeout(7000)});
    if (!r.ok) {
      const j=await r.json().catch(()=>({}));
      const e=new Error('Firestore request failed');
      e.code=j.error?.status||r.status;
      throw e;
    }
    return r.json();
  }
  function snapshot(d) {
    return {id:d?.name?.split('/').at(-1),data:()=>d?fromFields(d.fields):undefined};
  }
  const commit=(writes,transaction)=>api(':commit',{writes,...(transaction?{transaction}:{})});
  function write(ref,data,mode) {
    return {
      update:{name:root+'/'+ref.path,fields:toFields(data)},
      ...(mode==='create'?{currentDocument:{exists:false}}:mode==='update'
        ?{currentDocument:{exists:true},updateMask:{fieldPaths:Object.keys(data)}}:{}),
    };
  }
  const doc=(path)=>({path,id:path.split('/').at(-1),set:(data)=>commit([write({path},data,'set')])});
  function collection(name) {
    return {
      doc:(id=crypto.randomUUID())=>doc(name+'/'+id),
      where:(key,operator,val)=>({get:async()=>{
        if(operator!=='==') throw Error('Unsupported query');
        const rows=await api(':runQuery',{structuredQuery:{
          from:[{collectionId:name}],where:{fieldFilter:{field:{fieldPath:key},op:'EQUAL',value:encode(val)}},limit:100,
        }});
        return {docs:rows.filter(r=>r.document).map(r=>snapshot(r.document))};
      }}),
    };
  }
  async function runTransaction(fn) {
    for(let attempt=0;attempt<3;attempt++){
      const {transaction}=await api(':beginTransaction',{});
      const writes=[];
      try {
        const data=await fn({
          get:async (ref)=>{
            const rows=await api(':batchGet',{documents:[root+'/'+ref.path],transaction});
            return snapshot(rows[0]?.found);
          },
          set:(ref,d)=>writes.push(write(ref,d,'set')),
          create:(ref,d)=>writes.push(write(ref,d,'create')),
          update:(ref,d)=>writes.push(write(ref,d,'update')),
        });
        if (writes.length) await commit(writes,transaction);
        else await api(':rollback',{transaction});
        return data;
      } catch(e) {
        try {await api(':rollback',{transaction});} catch {/* expired or committed */}
        if(e.code!=='ABORTED'||attempt===2) throw e;
      }
    }
  }
  return {collection,doc,runTransaction};
}
