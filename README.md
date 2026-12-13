# EPSOM Prep Hub — V2 backend starter

This is a test-only setup package, not a connected production application. `index.html` is the original V1.1 browser-local demo, intentionally unchanged. `schema.sql` is a proposed first database migration; `curriculum_seed.sql` imports the V1.1 curriculum. Neither SQL script has been run against a live Supabase instance. No real student evidence or staff data should be added.

## Setup
1. Create a new, private GitHub repository named `epsom-prep-hub` (not the IBCP repository). Upload the files if desired. GitHub Pages is not required at this stage. Keep school curriculum and code private unless approved.
2. Create a separate Supabase test project. In SQL Editor run `schema.sql` once, then `curriculum_seed.sql` once. Use a fresh project. If an error occurs, stop and inspect it before retrying.
3. Confirm the Tables list contains staff, academic_years, classes, assignments, terms, curriculum, settings, progress, evidence, comments. Check that prep-evidence is private. No staff or class accounts are created by these scripts.
4. Next stage: set up test authentication, provision the first administrator by verified auth user UUID, and connect the V1.1 front end to the new schema. Do not publish a live site until this is implemented and tested. Only use the publishable key in browser code, never a secret/service-role key or database password.

## Remaining work
- School-authorised Google OAuth, allowlisted staff onboarding and initial admin provisioning.
- Frontend API wiring, class management, year rollover, review approvals, audit logs, immutable historical versions, upload retry/cleanup, export and evidence validation.
- Database constraints and RLS tests, including anonymous access, non-staff accounts, cross-class and cross-year access, inactive staff, teacher role changes, locked terms, archived years, private storage reads and writes. Review admin write permissions and historical protections before production.
- School IT approval, retention policy and safeguarding review. Use fictional accounts and anonymised synthetic project samples only during tests.
