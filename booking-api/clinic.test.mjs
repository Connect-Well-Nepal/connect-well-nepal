import test from 'node:test';
import assert from 'node:assert/strict';
import {createClinic} from './clinic.mjs';
import {firestore} from './firestore-rest.mjs';

const project='connect-well-test-123';
const env={CLINIC_FIREBASE_PROJECT:project,TEST_EMAILS:'patient@example.test,clinician@example.test',
  FIRESTORE_CLIENT_EMAIL:'cwn-preview@'+project+'.iam.gserviceaccount.com',FIRESTORE_PRIVATE_KEY:'unused',
  CWN_AGORA_FREE_TIER_VERIFIED:'true',AGORA_APP_ID:'a'.repeat(32),AGORA_CERTIFICATE:'b'.repeat(32)};
const ok=(data,status=200)=>Response.json(data,{status});
const reply=(status,data)=>ok(data,status);
const req=new Request('https://preview.example.test/v1/clinic');

test('clinic rejects promotion of the production config, anonymous and uninvited users',async()=>{
  let calls=0;
  const create=(email)=>createClinic({authenticate:async()=>{
    if (!email) throw Error('Unauthenticated');
    return {email,uid:'one'};
  },provisioning:async()=>{calls++;}});
  assert.equal((await create(null)(req,env,reply,{action:'directory'})).status,401);
  assert.equal((await create('other@example.test')(req,env,reply,{action:'directory'})).status,403);
  assert.equal((await create('patient@example.test')(req,{...env,CLINIC_FIREBASE_PROJECT:'connect-well-nepal'},reply,{action:'directory'})).status,503);
  assert.equal((await create('patient@example.test')(req,env,reply,{action:'book',symptoms:'should not be sent'})).status,400);
  assert.equal(calls,0);
});
test('first-release booking accepts chat and clinic visits without audio or video',async()=>{
  const preview=createClinic({authenticate:async()=>({uid:'p',email:'patient@example.test'}),
    provisioning:async()=>({}),handle:async(_db,_uid,input)=>({type:input.type})});
  const textOnly={...env,CWN_AGORA_FREE_TIER_VERIFIED:'false'};
  for (const action of ['book','reschedule']) {
    assert.equal((await preview(req,textOnly,reply,{action,type:'video'})).status,400);
    assert.equal((await preview(req,textOnly,reply,{action,type:'voice'})).status,400);
    const accepted=await preview(req,textOnly,reply,{action,type:'chat'});
    assert.equal(accepted.status,200);
    assert.equal((await accepted.json()).type,'chat');
    assert.equal((await preview(req,textOnly,reply,{action,type:'in_person'})).status,200);
  }
});
test('only assigned participants get short-lived web/mobile call credentials',async()=>{
  const a={doctorId:'d',patientId:'p',date:'2026-12-20',status:'confirmed',type:'video',startMs:Date.now(),room:'test-only-room'};
  const db={collection:(name)=>({doc:(id)=>({id,name})}),runTransaction:(fn)=>fn({
    get:async(r)=>({data:()=>r.name==='appointments'?a:{role:'careProvider',isVerifiedDoctor:true}}),
  })};
  const create=(uid)=>createClinic({
    authenticate:async()=>({uid,email:'patient@example.test'}),provisioning:async()=>db,
  });
  const request={action:'ticket',appointmentId:'x'};
  const p=await create('p')(req,env,reply,request);
  const d=await create('d')(req,env,reply,request);
  assert.equal(p.status,200);assert.equal(d.status,200);
  const left=await p.json(),right=await d.json();
  assert.equal(left.channel,right.channel);assert.notEqual(left.uid,right.uid);
  assert.ok(left.token.startsWith('007'));assert.ok(left.ttl<=600);
  assert.equal((await create('other')(req,env,reply,request)).status,409);
  a.status='pending';
  assert.equal((await create('p')(req,env,reply,request)).status,409);
  assert.equal((await create('p')(req,{...env,CWN_AGORA_FREE_TIER_VERIFIED:'false'},reply,request)).status,503);
});
test('Firestore adapter preserves all writes in the same transaction and retries contention',async()=>{
  const calls=[];
  let commits=0;
  const db=firestore(project,'fake-only',async(url,opts)=>{
    const action=url.split(':').at(-1);
    const body=JSON.parse(opts.body);
    calls.push({action,body});
    if(action==='beginTransaction') return ok({transaction:'transaction-'+commits});
    if(action==='batchGet') return ok([{found:{name:body.documents[0],fields:{
      availableSince:{timestampValue:'2026-12-20T12:00:00Z'},
      entries:{arrayValue:{values:[]}},
    }}}]);
    if(action==='commit' && commits++===0) return ok({error:{status:'ABORTED'}},409);
    return ok({});
  });
  await db.runTransaction(async(tx)=>{
    const ref=db.doc('calendars/u_2026-12-20');
    const existing=(await tx.get(ref)).data();
    assert.equal(existing.availableSince.toMillis(),Date.parse('2026-12-20T12:00:00Z'));
    tx.set(ref,{entries:[{id:'test', startMs:12}]});
    tx.update(db.doc('appointments/test'),{status:'confirmed'});
  });
  assert.equal(commits,2);
  const last=calls.at(-1);
  assert.equal(last.body.transaction,'transaction-1');
  assert.equal(last.body.writes.length,2);
  assert.deepEqual(last.body.writes[1].updateMask,{fieldPaths:['status']});
});
