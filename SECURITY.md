# H2HFITNESS security release gates

## Automated on every CI run
- SQL privilege and RLS smoke tests, including anonymous table/column allowlist and callable privileged function allowlist.
- Transactional local fixtures: member A vs B, private health, membership, chat, schedule, notifications, staff and platform-admin role checks.
- Local Auth: one-time recovery, expired recovery token, cross-account profile isolation, role mutation, invalid-password rate limit.
- Persistent AI quota: per-minute, per-member/day, global/day (no AI provider requests).
- Reachable Git history and mobile source scans for known private credential patterns.
- Resolved Dart package scan against OSV; fail closed if the scan cannot be performed or finds advisories.
- Locked dependency versions; Flutter analysis/tests, Edge Function type checks, Android debug APK build.

Do not run the synthetic Auth or SQL fixtures against a live database. Never store service_role, AI provider secrets, backup data, or real user personal data in Git. Security incidents should be reported privately to the salon/project owner, not in a public issue.

## Production release checklist (must be verified by the project owner)
- Auth: confirm email-only setup, sign-in and OTP rate limits, token/recovery expiry, leaked-password protection, staff MFA and session revocation.
- Storage: no public health/personal data buckets; if file uploads are introduced, enforce size/type restrictions and RLS server-side.
- Backups: confirm automatic schedule and retention; test restoring a backup to an isolated environment. No production backup data in CI.
- Inspect Supabase Security Advisor warnings; document deliberate public read-only catalogue and validated public owner application exceptions.
- Validate actual adult staff and synthetic member accounts on a real Android device; review logs for personal data and raw exceptions.
- Confirm AI provider billing caps separately from application request limits.
- Payments are not implemented; do not enable paid entitlements without verified server-side payment events.
- Release a signed production build only after all mandatory checks succeed; debug APK is for testing.
- Review applicable privacy and app-store requirements with the salon owner; passing automated tests is not a legal or security certification.

Reference: https://supabase.com/docs/guides/auth/rate-limits
Reference: https://supabase.com/docs/guides/auth/password-security
Reference: https://supabase.com/docs/guides/platform/backups
