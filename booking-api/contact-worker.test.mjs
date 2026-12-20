import test from 'node:test';
import assert from 'node:assert/strict';
import {DatabaseSync} from 'node:sqlite';
import {readFileSync} from 'node:fs';
import worker from './contact-worker.mjs';

function setup(){
  const db=new DatabaseSync(':memory:');
  db.exec(readFileSync(new URL('./contact-migrations/0001_contact.sql',import.meta.url),'utf8'));
  const env={
    CONTACT_DB:{prepare:sql=>({bind:(...values)=>({
      run:async()=>({meta:{changes:db.prepare(sql).run(...values).changes}}),
      all:async()=>({results:db.prepare(sql).all(...values)}),
    })})},
    CONTACT_RATE_SECRET:'local-test-secret'.repeat(3),CONTACT_ADMIN_TOKEN:'admin-test-token'.repeat(3),
    CONTACT_ORIGIN:'https://www.connectwellnepal.org',
  };
  const address='192.0.2.42';
  const root='https://contact.example.test/v1/contact';
  const data={first:'सीता',last:'शर्मा',email:'user@example.test',role:'Parent or caregiver'};
  const req=(body=data,origin=env.CONTACT_ORIGIN,ip=address)=>new Request(root,{method:'POST',headers:
    {'Content-Type':'application/json',Origin:origin,'CF-Connecting-IP':ip},body:JSON.stringify(body)});
  const read=(token=env.CONTACT_ADMIN_TOKEN,origin)=>worker.fetch(new Request(root+'/admin',{headers:
    {Authorization:'Bearer '+token,...(origin?{Origin:origin}:{})}}),env);
  return {db,env,root,data,req,read};
}
test('direct submission persists exactly the contact fields; duplicate does not create a new inquiry',async()=>{
  const {db,env,req,read}=setup();
  const response=await worker.fetch(req(),env);
  assert.equal(response.status,202);
  assert.equal(response.headers.get('Access-Control-Allow-Origin'),env.CONTACT_ORIGIN);
  assert.deepEqual(await response.json(),{ok:true,message:'Your inquiry was saved.'});
  assert.equal((await worker.fetch(req(),env)).status,202);
  const r=await read();
  assert.equal(r.status,200);
  const {inquiries:[row]}=await r.json();
  assert.deepEqual(Object.keys(row),['first_name','last_name','email','role','created']);
  assert.equal(row.first_name,'सीता');
  assert.equal(db.prepare('SELECT count(*) AS n FROM contact_requests').get().n,1);
  assert.match(db.prepare('SELECT rate_key FROM contact_requests').get().rate_key,/^[a-f0-9]{64}$/);
});
test('rejects health fields, unlisted origins, invalid names and anonymous/admin browser reads',async()=>{
  const {db,env,root,data,req,read}=setup();
  for(const b of [{...data,medical:'test record'}, {...data,first:'bad@example.test'}, {...data,role:'bad role'}, {...data,last:'x'.repeat(1050)}]){
    assert.equal((await worker.fetch(req(b),env)).status,400);
  }
  assert.equal((await worker.fetch(req(data,'https://other.example.test'),env)).status,403);
  assert.equal((await worker.fetch(new Request(root,{headers:{Origin:env.CONTACT_ORIGIN}}),env)).status,405);
  assert.equal((await read('wrong')).status,403);
  assert.equal((await read(env.CONTACT_ADMIN_TOKEN,env.CONTACT_ORIGIN)).status,403);
  assert.equal(db.prepare('SELECT count(*) AS n FROM contact_requests').get().n,0);
});
test('throttles bursts and clears aged contact records',async()=>{
  const {db,env,data,req,read}=setup();
  for(let i=0;i<6;i++){
    const r=await worker.fetch(req({...data,email:'user'+i+'@example.test'}),env);
    assert.equal(r.status,i<5?202:429);
  }
  db.exec('UPDATE contact_requests SET created=0');
  assert.deepEqual((await(await read()).json()).inquiries,[]);
  await worker.scheduled(null,env);
  assert.equal(db.prepare('SELECT count(*) AS n FROM contact_requests').get().n,0);
});
