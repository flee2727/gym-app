# Edge Functions

## qr-gateway

Deploy after linking your Supabase project:

```bash
supabase functions deploy qr-gateway
supabase secrets set DOOR_SCANNER_SECRET='use-a-long-random-secret'
```

Supabase provides `SUPABASE_URL`, `SUPABASE_ANON_KEY`, and
`SUPABASE_SERVICE_ROLE_KEY` to deployed Edge Functions. Never copy the
service-role key into Flutter or commit it to Git.

POST `{ "action": "create" }` with a member access token to issue a 30-second,
single-use QR token. POST `{ "action": "redeem", "token": "..." }` with the
scanner's `x-door-secret` to redeem it. Scanner secret rotation and secure
transport are operational requirements. Hardware unlocking is intentionally
not implemented by this endpoint; integrate a separately authenticated
controller after the physical access system is selected.
