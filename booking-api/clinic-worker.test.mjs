import assert from 'node:assert/strict';
import {test} from 'node:test';
import worker from './clinic-worker.mjs';

const send = (path, init, env = {}) => worker.fetch(new Request('https://example.test' + path, init), env);
const clinic = {method: 'POST', body: JSON.stringify({action: 'directory'}), headers: {'Content-Type': 'application/json'}};

test('clinic deployment excludes the separate intake and staff endpoints', async () => {
  for (const path of ['/v1/slots', '/v1/start', '/v1/verify', '/v1/staff/decision']) {
    assert.equal((await send(path, clinic)).status, 404);
  }
});

test('clinic denies requests without its isolated configuration and rejects unlisted origins', async () => {
  assert.equal((await send('/v1/clinic', clinic, {CLINIC_FIREBASE_PROJECT: 'connect-well-nepal-staging'})).status, 503);
  assert.equal((await send('/v1/clinic', {...clinic, headers: {...clinic.headers, Origin: 'https://other.example'}})).status, 403);
});
