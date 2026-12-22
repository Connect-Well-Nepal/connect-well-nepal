const test = require('node:test');
const assert = require('node:assert/strict');

test('staging signup requires verified invitation and cannot grant privileges',
  {skip: !process.env.CWN_INVITE_RULES_EMULATOR || !process.env.FIRESTORE_EMULATOR_HOST},
  async () => {
    const {Firestore} = require('firebase-admin/firestore');
    const projectId = 'demo-connect-well';
    const db = new Firestore({projectId});
    const base = 'http://' + process.env.FIRESTORE_EMULATOR_HOST +
      '/v1/projects/' + projectId + '/databases/(default)/documents/';
    const enc = v => Buffer.from(JSON.stringify(v)).toString('base64url');
    const user = 'invited';
    const email = user + '@example.org';
    const fields = {
      id:{stringValue:user}, name:{stringValue:'Synthetic patient'},
      email:{stringValue:email}, role:{stringValue:'patient'},
      createdAt:{stringValue:'2026-12-22T00:00:00.000Z'},
      isEmailVerified:{booleanValue:true}, isVerifiedDoctor:{booleanValue:false},
      isAdmin:{booleanValue:false}, isAvailableNow:{booleanValue:false},
    };
    async function call(uid, path, body, verified=true) {
      const t = enc({alg:'none',typ:'JWT'})+'.'+enc({
        sub:uid,user_id:uid,aud:projectId,email:uid+'@example.org',
        email_verified:verified,iat:Math.floor(Date.now()/1000),
        exp:Math.floor(Date.now()/1000)+600,
        iss:'https://securetoken.google.com/'+projectId})+'.';
      const r = await fetch(base+path,{method:body?'PATCH':'GET',
        headers:{authorization:'Bearer '+t,'content-type':'application/json'},
        ...(body?{body:JSON.stringify({fields:body})}:{})});
      return r.status;
    }
    try {
      await db.doc('users/'+user).delete();
      await db.doc('clinicInvites/'+email).delete();
      assert.equal(await call(user,'users/'+user,fields),403);
      await db.doc('clinicInvites/'+email).set({enabled:true,role:'patient'});
      assert.equal(await call('stranger','clinicInvites/'+email),403);
      assert.equal(await call(user,'clinicInvites/'+email),200);
      assert.equal(await call(user,'users/'+user,fields,false),403);
      assert.equal(await call(user,'users/'+user,{...fields,role:{stringValue:'doctor'}}),403);
      assert.equal(await call(user,'users/'+user,{...fields,isAdmin:{booleanValue:true}}),403);
      assert.equal(await call(user,'users/'+user,{...fields,isVerifiedDoctor:{booleanValue:true}}),403);
      assert.equal(await call(user,'users/'+user,fields),200);
      assert.equal(await call(user,'users/'+user+'?updateMask.fieldPaths=medicalHistory',{medicalHistory:{stringValue:'synthetic'}}),403);
      assert.equal(await call(user,'users/'+user+'?updateMask.fieldPaths=name',{name:{stringValue:'Synthetic Name'}},false),403);
      assert.equal(await call(user,'users/'+user+'?updateMask.fieldPaths=role',{role:{stringValue:'doctor'}}),403);
      assert.equal(await call(user,'clinicInvites/'+email,{role:{stringValue:'doctor'}}),403);
    } finally {
      await db.doc('users/'+user).delete();
      await db.doc('clinicInvites/'+email).delete();
      await db.terminate();
    }
  });
