# Gym App — Product Specification

This repository implements the Turkish-language gym management and member application described in the project brief.

## Roles
- `member`: member-facing features and own records.
- `pt`: assigned members' training and permitted health context.
- `dietitian`: nutrition data for assigned members.
- `owner`: gym administration; no access to private messages.
- `reception`: limited member lookup and check-in operations.

## MVP scope (Stage 1)
1. Flutter project skeleton and Supabase client configuration.
2. PostgreSQL schema and Row Level Security for profiles, memberships, check-ins, QR tokens, health forms, consents and contracts.
3. Auth and registration screens are deliberately not included in this first delivery.

## Security invariants
- RLS is enabled on every application table.
- A member can access only their own records.
- PT/dietitian access is restricted to active assignments.
- Reception access is limited to member directory fields and check-ins.
- Owner has no policy granting access to `messages` (private messaging is a later stage).
- Owner health-form reads go through an audited RPC. Direct owner SELECT on health_forms is denied because PostgreSQL does not provide a normal SELECT trigger for reliable auditing.
- QR tokens are created/redeemed by trusted Edge Functions; clients cannot read or mint them.
- No secrets or service-role keys are committed to this repository.

## Data protection
Health information is sensitive personal data. Production deployment requires a reviewed KVKK notice/consent flow, retention policy, access audit review, encryption/key-management design, and legal/security review. Database encryption at rest alone is not a substitute for application-level access controls.
