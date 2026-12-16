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

## meal-analysis

Deploy the member-owned meal nutrition estimate function:

```bash
supabase functions deploy meal-analysis
supabase secrets set AI_API_KEY='your-server-side-provider-key'
# Optional:
supabase secrets set AI_MODEL='gpt-4o-mini'
```

The function validates the caller's Supabase session and checks that the meal
is visible to that member before sending its description to the AI provider.
The provider key and service-role key remain server-side. Estimates are
informational only and are not medical or treatment advice.
