import {readiness,jsonHealth} from './health.mjs';
export default { async fetch(request,env) {
  const path = new URL(request.url).pathname;
  if (path !== '/health' && path !== '/ready') return env.ASSETS.fetch(request);
  if (!['GET','HEAD'].includes(request.method)) return new Response(null,{status:405});
  const result = jsonHealth(path === '/health' || await readiness());
  return request.method === 'HEAD' ? new Response(null,{status:result.status,headers:result.headers}) : result;
}};
