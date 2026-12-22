# Edge Functions

## meal-analysis

Deploy the member-owned meal nutrition estimate function:

```bash
supabase functions deploy meal-analysis
supabase secrets set GROQ_API_KEY='your-server-side-groq-key'
# Optional:
supabase secrets set GROQ_MODEL='openai/gpt-oss-20b'
# Global kill switch. Set to true only after the AI notice and legal review are complete.
supabase secrets set AI_TRANSFER_APPROVED='true'
```

The function validates the caller's Supabase session and checks that the meal
is visible to that member before sending its description to the AI provider.
The provider key and service-role key remain server-side. Estimates are
informational only and are not medical or treatment advice.

## owner-assistant / sports-assistant

Deploy both authenticated AI assistants:

```bash
supabase functions deploy owner-assistant
supabase functions deploy sports-assistant
```

They require `GROQ_API_KEY` and `AI_TRANSFER_APPROVED=true`, plus an accepted
`ai_transfer_permissions` row for notice version `v1`. `sports-assistant`
requires a verified adult (`adult_review_recorded`); guardian-verified minors
are refused until a separately reviewed minor flow exists.

All three call `public.reserve_ai_request(actor_id)` before contacting the
provider. The function and the `ai_request_budget` table come from
`20261221181000_ai_budget_and_minor_safety.sql`. It allows 30 requests per
rolling hour per user and is executable only by `service_role`. If the RPC is
missing the functions fail closed with 503, so apply migrations before deploying.

## push-delivery

Processes due rows in `notification_outbox` and sends them to registered
`push_devices` tokens through Firebase Cloud Messaging HTTP v1.

Deploy:

```bash
supabase functions deploy push-delivery
supabase secrets set FCM_SERVICE_ACCOUNT_JSON="$(cat service-account.json)"
supabase secrets set PUSH_WORKER_SECRET='long-random-secret'
```

`FCM_SERVICE_ACCOUNT_JSON` is the Firebase service account JSON from
Firebase Console > Project settings > Service accounts. Keep it server-side.
`PUSH_WORKER_SECRET` is any long random value shared with the scheduler.

`20261221180000_push_delivery_hardening.sql` adds the dispatch claim RPC,
attempt counters and optional `pg_cron` scheduling. The worker claims due rows
with `public.claim_due_notifications(50)` (`FOR UPDATE SKIP LOCKED`), so two
overlapping runs cannot send the same notification twice. A row is retried at
most 8 times and is then marked with `exhausted_at`.

The migration schedules a one-minute job only when `pg_cron`, `pg_net` and the
Vault secrets `h2h_push_worker_url` and `h2h_push_worker_secret` exist. Set them
with:

```sql
select vault.create_secret('https://<project>.supabase.co/functions/v1/push-delivery', 'h2h_push_worker_url');
select vault.create_secret('<long-random-secret>', 'h2h_push_worker_secret');
```

Without Vault the migration prints a notice and leaves scheduling to the
dashboard. A recipient with no registered device is marked processed; temporary
FCM failures stay pending for the next run. Invalid or unregistered tokens are
removed from `push_devices`. Device registration now requires the per-install
`device_id`; the old two-argument overload was dropped to prevent token
takeover.
