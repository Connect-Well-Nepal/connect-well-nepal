import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {timingSafeEqual} from 'node:crypto';
import {DatabaseSync} from 'node:sqlite';
import {test} from 'node:test';
import {createWorker} from './worker.mjs';

Object.defineProperty(crypto.subtle,'timingSafeEqual',{value:timingSafeEqual});
function setup() {
  const sql = new DatabaseSync(':memory:');
  sql.exec(readFileSync(new URL('./migrations/0001_pilot.sql',import.meta.url),'utf8'));
  sql.exec("INSERT INTO slots VALUES ('one','2099-01-01T09:00:00.000Z',1),('two','2099-01-01T10:00:00.000Z',1)");
  const binding={prepare:q=>({bind:(...args)=>{
    const run=()=>({meta:{changes:Number(sql.prepare(q).run(...args).changes)}});
    return {run, first:()=>sql.prepare(q).get(...args),all:()=>({results:sql.prepare(q).all(...args)})};
  }}),batch(qs){sql.exec('BEGIN');try {const results=qs.map(q=>q.run());sql.exec('COMMIT');return results;}catch(e){sql.exec('ROLLBACK');throw e;}}};
  const env = {DB:binding,CODE_SECRET:'test secret only xxxxxxxxxxxxxxxxx',STAFF_KEY:'test staff only xxxxxxxxxxxxxxxxx',TEST_EMAILS:'a@example.test,b@example.test',ALLOWED_ORIGINS:'https://preview.example.test'};
  const mail=[];
  const worker=createWorker(async(_env,email,subject,text,key)=>{ mail.push({email,subject,text,key}); return true; });
  const request=async(path,data,headers={})=>{
    const r=await worker.fetch(new Request('https://api.example.test/v1/'+path,{method:data?'POST':'GET',headers:{'Content-Type':'application/json',...headers},body:data?JSON.stringify(data):undefined}),env);
    return {...await r.json(),http:r.status};
  };
  const start=async(email='a@example.test',purpose='booking',value='one')=>{
    const r=await request('start',{email,purpose,value});
    assert.equal(r.http,201,JSON.stringify(r));
    return {challenge:r.challenge,code:mail.at(-1).text.match(/\d{8}/)[0]};
  };
  return {request,start,mail,sql,env};
}
test('email-only flow persists pending request and verifies staff decision',async()=>{
  const {request,start,mail,sql,env}=setup();
  assert.equal((await request('slots')).slots.length,2);
  const a=await start(), b=await start('b@example.test');
  assert.equal((await request('verify',a)).http,201);
  assert.equal(sql.prepare('SELECT status FROM bookings').get().status,'pending');
  assert.equal((await request('verify',a)).http,400);
  assert.equal((await request('verify',b)).http,409);
  assert.equal((await request('slots')).slots.length,1);
  const decision={id:a.challenge,action:'confirmed'};
  assert.equal((await request('staff/decision',decision)).http,403);
  const done=await request('staff/decision',decision,{Authorization:'Bearer '+env.STAFF_KEY});
  assert.equal(done.emailed,true);
  assert.equal(sql.prepare('SELECT status FROM bookings').get().status,'confirmed');
  assert.equal(mail.at(-1).email,'a@example.test');
});
test('role signup is saved once and quota survives consumed challenges',async()=>{
  const {request,start,sql}=setup();
  for (let i=0;i<3;i++) {
    const r=await request('verify',await start('a@example.test','access','nurse'));
    assert.equal(r.status,'registered');
  }
  assert.equal(sql.prepare('SELECT count(*) AS count FROM early_access').get().count,1);
  assert.equal((await request('start',{email:'a@example.test',purpose:'access',value:'nurse'})).http,429);
  assert.equal((await request('start',{email:'other@example.test',purpose:'access',value:'doctor'})).http,403);
});
test('wrong, expired, and cross-origin requests fail without a booking',async()=>{
  const {request,start,sql}=setup();
  const a=await start();
  for(let i=0;i<5;i++) assert.equal((await request('verify',{...a,code:a.code==='00000000'?'11111111':'00000000'})).http,400);
  assert.equal((await request('verify',a)).http,400);
  const b=await start();
  sql.prepare('UPDATE challenges SET expires=1 WHERE id=?').run(b.challenge);
  assert.equal((await request('verify',b)).http,400);
  assert.equal((await request('slots',null,{Origin:'https://other.example.test'})).http,403);
  assert.equal(sql.prepare('SELECT count(*) AS count FROM bookings').get().count,0);
});
