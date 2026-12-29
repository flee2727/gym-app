// This is the same public client key already shipped in admin-web, never a service secret.
export const publicUrl = 'https://mrtetbocgwbihnyuvnjv.supabase.co';
export const publicKey = 'sb_publishable_GLe_KF1yLFy5K4iEt1vmpg_QMYPOIYm';
export async function readiness(fetcher = fetch, url = publicUrl, key = publicKey) {
  try {
    const target = new URL('/rest/v1/rpc/h2h_readiness', url);
    if (target.protocol !== 'https:' || target.username || target.password ||
        !key || key.startsWith('sb_secret_')) return false;
    const res = await fetcher(target, {method:'POST',headers:{apikey:key,'Content-Type':'application/json'},body:'{}',signal:AbortSignal.timeout(3000)});
    return res.ok && await res.json() === true;
  } catch { return false; }
}
export function jsonHealth(ok) {
  return Response.json({ok}, {status:ok ? 200 : 503, headers:{'Cache-Control':'no-store'}});
}
