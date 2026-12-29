import {performance} from 'node:perf_hooks';
import assert from 'node:assert/strict';
import {readiness} from './health.mjs';
const start=performance.now();
let requests=0;
for(let batch=0;batch<20;batch++){
 const results=await Promise.all(Array.from({length:50},()=>readiness(async()=>{requests++;return Response.json(true)})));
 assert.ok(results.every(Boolean));
}
console.log(JSON.stringify({requests,elapsedMs:Math.round(performance.now()-start),scope:'mocked readiness only'}));
