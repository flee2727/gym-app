# Platform administrator access

The platform review console is protected by the Supabase Auth JWT `app_metadata.platform_admin` claim. It is not a profile field and cannot be set by the mobile client.

Provision the trusted platform operator manually in the Supabase SQL editor, replacing the UUID with the operator's already-registered Auth user ID:

```sql
update auth.users
set raw_app_meta_data = coalesce(raw_app_meta_data, '{}'::jsonb)
  || jsonb_build_object('platform_admin', true)
where id = 'REPLACE-WITH-OPERATOR-USER-UUID';
```

Require MFA and a strong password for this account. The operator must sign out and sign back in to receive a fresh JWT claim. Never add a client-side setting that writes this claim. Never put a service-role key in the app.

The review RPCs independently verify the signed JWT claim on every request. They list applications only to platform admins; approval requires a matching verified Auth email and an existing member profile, then atomically grants the owner role and writes the single gym settings. Rejection requires a reason. Pending-only row locking and a global advisory lock prevent double reviews and competing owner approvals.

This is a single-salon installation. Do not grant platform_admin to the salon owner or ordinary staff.
