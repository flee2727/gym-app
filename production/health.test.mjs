import {test} from 'node:test';
import assert from 'node:assert/strict';
import {readiness,jsonHealth} from './health.mjs';
import worker from './worker.mjs';
test('readiness only succeeds on real boolean true',async()=>{
  assert.equal(await readiness(async()=>Response.json(true)),true);
  assert.equal(await readiness(async()=>Response.json({ok:true})),false);
  assert.equal(await readiness(async()=>new Response('no',{status:503})),false);
  assert.equal(await readiness(async()=>{throw Error('private token');}),false);
});
test('health errors only expose boolean status',async()=>{
  assert.equal(jsonHealth(false).status,503);
  assert.deepEqual(await jsonHealth(false).json(),{ok:false});
});
test('liveness, method protection and asset routing',async()=>{
  const env={ASSETS:{fetch:async()=>new Response('asset')}};
  assert.equal((await worker.fetch(new Request('https://test/health'),env)).status,200);
  assert.equal((await worker.fetch(new Request('https://test/health',{method:'POST'}),env)).status,405);
  assert.equal(await (await worker.fetch(new Request('https://test/index.html'),env)).text(),'asset');
});
