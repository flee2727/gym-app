import express from 'express';
import {randomUUID} from 'node:crypto';
import {readiness} from './production/health.mjs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

const app = express();
const PORT = Number(process.env.PORT) || 3000;
const HOST = '0.0.0.0';
const staticDir = path.join(__dirname, 'admin-web');

app.disable('x-powered-by');

app.use((_req, res, next) => {
  res.setHeader('X-Content-Type-Options', 'nosniff');
  res.setHeader('Referrer-Policy', 'no-referrer');
  res.setHeader('Permissions-Policy', 'camera=(), microphone=(), geolocation=()');
  res.setHeader(
    'Content-Security-Policy',
    "default-src 'self'; script-src 'self' 'unsafe-inline' https://cdn.jsdelivr.net; style-src 'self' 'unsafe-inline'; connect-src 'self' https://mrtetbocgwbihnyuvnjv.supabase.co wss://mrtetbocgwbihnyuvnjv.supabase.co https://cdn.jsdelivr.net; img-src 'self' data: https:; font-src 'self' data:; object-src 'none'; base-uri 'self'; form-action 'self'"
  );
  res.setHeader('Cache-Control', 'no-store');
  res.setHeader('X-Robots-Tag', 'noindex, nofollow');
  next();
});

// Bounded per-process limit for the static Node server. No trust in forwarded IP headers.
const windows = new Map();
app.use((req,res,next) => {
  const now = Date.now();
  const ip = req.ip || 'unknown';
  if (windows.size >= 10000) {
    for(const [key,v] of windows) if(v.expires <= now) windows.delete(key);
    if(windows.size >= 10000 && !windows.has(ip)) return res.status(503).json({error:'Service temporarily unavailable'});
  }
  let entry = windows.get(ip);
  if(!entry || entry.expires <= now) {entry={count:0,expires:now+60000};windows.set(ip,entry);}
  if(++entry.count > 240) return res.set('Retry-After','60').status(429).json({error:'Too many requests'});
  res.set('X-Request-ID',randomUUID());
  next();
});
app.get('/ready',async (_req,res) => {
  const ok = await readiness();
  res.status(ok ? 200 : 503).json({ok});
});

app.get('/health', (_req, res) => {
  res.json({ ok: true });
});

app.use(express.static(staticDir, { index: 'index.html', dotfiles: 'deny' }));

app.use((req, res) => {
  if (req.method === 'GET' || req.method === 'HEAD') {
    return res.sendFile(path.join(staticDir, 'index.html'));
  }
  return res.status(404).json({ error: 'Not found' });
});

app.use((err,_req,res,next) => {
  if(res.headersSent) return next(err);
  console.warn(JSON.stringify({event:'web_request_failed', requestId:res.get('X-Request-ID'),status:500}));
  res.status(500).json({error:'Service temporarily unavailable'});
});

app.listen(PORT, HOST, () => {
  console.log(`H2H FITNESS admin web listening on http://${HOST}:${PORT}`);
});
