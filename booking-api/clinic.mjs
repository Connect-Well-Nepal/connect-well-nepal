import {createRemoteJWKSet,jwtVerify} from 'jose';
import {firestore,serviceAccess} from './firestore-rest.mjs';
import visits from '../functions/visits.js';

const keys=createRemoteJWKSet(new URL('https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com'));
const cfgOk = (name)=>typeof name==='string' && /^[a-z][a-z0-9-]{4,29}$/.test(name)
  && name!=='connect-well-nepal' && name!=='demo-connect-well';
const csv = (s='') => s.split(',').map(x=>x.trim()).filter(Boolean);
async function identity(req, project) {
  const a=req.headers.get('Authorization')||'';
  if (!a.startsWith('Bearer ') || a.length>12_000) throw Error('Missing credential');
  const {payload}=await jwtVerify(a.slice(7),keys,{
    issuer:'https://securetoken.google.com/'+project,audience:project,
    algorithms:['RS256'],requiredClaims:['exp','iat','sub'],
  });
  if (typeof payload.sub!=='string'||!/^[a-zA-Z0-9_-]{1,128}$/.test(payload.sub)
    || payload.email_verified!==true || typeof payload.email!=='string') throw Error('Unverified user');
  return {uid:payload.sub,email:payload.email.toLowerCase()};
}

export function createClinic({authenticate=identity, provisioning, handle=visits.handle}={}) {
  return async function clinic(req,env,reply,input) {
    const project=env.CLINIC_FIREBASE_PROJECT;
    const allow=csv(env.TEST_EMAILS).map(x=>x.toLowerCase());
    if (!cfgOk(project)||!allow.length||
        !env.FIRESTORE_CLIENT_EMAIL?.endsWith('@'+project+'.iam.gserviceaccount.com')||
        !env.FIRESTORE_PRIVATE_KEY) return reply(503,{error:'The private clinic preview is not configured.'});
    let user;
    try {user=await authenticate(req,project);} catch {return reply(401,{error:'Sign in using a verified test account.'});}
    if (!allow.includes(user.email)) return reply(403,{error:'This account is not on the private test list.'});
    const actions=['directory','slots','book','reschedule','cancel','decline','confirm','complete','rate','ticket','requestDeletion'];
    if (!actions.includes(input.action)) return reply(400,{error:'Unknown visit action.'});
    if (input.symptoms?.length) return reply(400,{error:'Do not enter medical information in this preview.'});
    const enabled=env.CWN_AGORA_FREE_TIER_VERIFIED==='true' &&
      /^[a-f0-9]{32}$/i.test(env.AGORA_APP_ID||'') && /^[a-f0-9]{32}$/i.test(env.AGORA_CERTIFICATE||'');
    if (input.action==='ticket' && !enabled) return reply(503,{error:'Private test calling is not configured yet.'});
    if (['book','reschedule'].includes(input.action) && !enabled && !['chat','in_person'].includes(input.type)) {
      return reply(400,{error:'Only online chat and participating clinic visits can be booked in this preview.'});
    }
    try {
      const db=provisioning ? await provisioning(env) : firestore(project,
        await serviceAccess(project,env.FIRESTORE_CLIENT_EMAIL,env.FIRESTORE_PRIVATE_KEY));
      const data=await handle(db,user.uid,input,{inPerson:true,...(enabled?{appId:env.AGORA_APP_ID,certificate:env.AGORA_CERTIFICATE}:{})});
      return reply(200,data);
    } catch(error) {
      if (error instanceof visits.VisitError) return reply(409,{error:error.message});
      return reply(503,{error:'The private clinic service is unavailable. Please try again.'});
    }
  };
}
export default createClinic();
