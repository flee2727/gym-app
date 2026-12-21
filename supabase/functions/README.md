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
`ai_transfer_permissions` row for notice version `v1`.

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

Schedule the function from Supabase Dashboard > Cron with a POST request,
the `x-push-worker-secret` header, and an empty JSON body. A one-minute
schedule is enough. A recipient with no registered device is marked processed;
temporary FCM failures stay pending for the next run. Invalid or unregistered
tokens are removed from `push_devices`.
