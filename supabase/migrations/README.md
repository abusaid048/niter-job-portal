# SQL migrations

Apply in filename order with `supabase db push` (run `supabase db push --dry-run` first).
**Never edit a migration that has been pushed** — add a new timestamped migration instead.

| # | Migration | Purpose |
|---|---|---|
| 1 | `20260831000001_initial_schema.sql` | ENUMs, all tables, constraints, indexes |
| 2 | `20260831000002_rls_policies.sql` | Row Level Security policies, helpers (`get_user_role`…), grants |
| 3 | `20260831000003_storage_policies.sql` | Storage bucket + upload policies |
| 4 | `20260831000004_recruiter_support.sql` | Recruiter module: job/company guards |
| 5 | `20260831000005_guard_fix.sql` | Workflow guard fixes |
| 6 | `20260831000006_alumni_applications.sql` | Alumni applications (Step 6) |
| 7 | `20260831000007_alumni_referral_read.sql` | Alumni referral read policies |
| 8 | `20260831000008_faculty_support.sql` | Faculty module (Step 7) |
| 9 | `20260831000009_faculty_guard_fix.sql` | Faculty guard fixes |
| 10 | `20260831000010_faculty_guard_strict.sql` | Stricter faculty guards |
| 11 | `20260831000011_admin_support.sql` | Admin module (Step 8) |
| 12 | `20260831000012_messaging_notifications.sql` | Messaging + notifications (Step 9) |
| 13 | `20260831000013_phase2_features.sql` | Phase-2: job reports, search columns (department, experience_level, skills, education, benefits) |
| 14 | `20260831000014_notification_triggers.sql` | In-app notification triggers |
| 15 | `20260831000015_email_notifications.sql` | Email triggers via pg_net → `send-email` function |
| 16 | `20260831000017_alumni_profile_extensions.sql` | Alumni profile parity tables (note: no `…00016` exists — historical gap, harmless) |
| 17 | `20260831000018_fix_students_batch_to_session.sql` | Rename students.batch → session |
| 18 | `20260831000019_fix_unread_count.sql` | Unread-count fixes |
| 19 | `20261009000001_admin_messaging_notifications.sql` | Admin messaging/notifications |
| 20 | `20261009000002_fix_unread_badge.sql` | Unread badge fix |
| 21 | `20261010000001_message_notification_delete.sql` | Message/notification delete policies |
| 22 | `20261011000001_notifications_delete_own.sql` | Notification delete-own policy |
| 23 | `20261012000001_application_completeness_guard.sql` | 70% profile-completeness gate on applications |
| 24 | `20261013000001_signup_role_allowlist.sql` | Fix A-01: signup role allowlist (no ADMIN self-registration) |
| 25 | `20261013000002_protect_users_privileged_columns.sql` | Block non-admins changing `users.role/status/is_verified` |
| 26 | `20261014000001_fk_profile_indexes.sql` | Fix A-02: FK indexes for profile/applicant tables |
| 27 | `20261015000001_seed_uploads_bucket.sql` | Fix A-03: seed private `uploads` storage bucket |
| 28 | `20261016000001_policy_hygiene.sql` | Placements policy rename; harden `skills` inserts |
| 29 | `20261016000002_grant_service_role_public.sql` | Explicit service_role grants on public schema |
| 30 | `20261017000001_recruiter_delete_closed_jobs.sql` | Recruiters may delete own CLOSED jobs |
| 31 | `20261221000001_enforce_account_status.sql` | B-01: ACTIVE-only enforcement (`get_user_role`/helpers + 52 policy patches + RPC gates + last-admin guard) |
| 32 | `20261222000001_fix_email_notifications.sql` | B-02/B-03: real Edge Function URL, Vault-backed token in `call_send_email`, revoke authenticated EXECUTE, `email_logs.status/error` |
| 33 | `20261223000001_placement_on_selected.sql` | B-04: placement row created on SELECTED (trigger + unique index + backfill; alumni `applicant_user_id`) |

## Deployment status

- Verified 2026-12-21 via `supabase migration list`: migrations 1–30 applied remotely, none pending.
- Migrations 31–33 applied 2026-12-21/22/23 respectively (re-verify with `supabase migration list`).
- Migrations are validated against local PostgreSQL (via Docker) before pushing to the remote Supabase project.
