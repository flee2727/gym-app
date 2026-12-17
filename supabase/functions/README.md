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
supabase secrets set GROQ_API_KEY='your-server-side-provider-key'
# Optional:
supabase secrets set GROQ_MODEL='openai/gpt-oss-20b'
```

The function validates the caller's Supabase session, requires an active PT
assignment, and checks that the meal belongs to that member before sending its
description to Groq. The provider key and service-role key remain server-side.
Estimates are informational only and are not medical or treatment advice.


## Free AI assistants (Groq)

The member sports assistant and owner operations assistant use the Groq API
through Supabase Edge Functions. The default model is `openai/gpt-oss-20b`.
No OpenAI API key is needed for these two assistants.

Configure the provider key only as a Supabase server secret:

```bash
supabase secrets set GROQ_API_KEY='your-provider-key'
# Optional model override:
supabase secrets set GROQ_MODEL='openai/gpt-oss-20b'
```

Do not place the key in Flutter, app configuration, Git, or chat. The free
provider tier has request/token limits; the app does not switch to a paid
provider or paid tier when a quota is reached. Requests fail closed when the
secret is missing or the provider quota is exhausted.

The member assistant is restricted server-side to members with an active PT
assignment and sends only that member's recent exercise logs and active PT
workout plan. The owner assistant is owner-only and sends aggregate operational
counts without member names, phone numbers, health forms, or individual records.
Neither assistant writes to operational tables or changes schedules.
