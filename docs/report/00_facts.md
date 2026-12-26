# 00 — Verified facts file (internal; not exported as a chapter)

> Source rule: every item below was read from the repository on 26 December 2026.
> Anything marked [TODO: not verified] must not be stated as fact in chapters.

## 1. Repository counts (measured)

| Metric | Value | How measured |
| --- | --- | --- |
| Client source lines (jsx/js/css under `client/src`) | 16,651 (`wc -l` over find) | `find client/src … \| wc -l` |
| Pages total (jsx/js under `client/src/pages`, components, hooks, context, utils, App counted in same wc where applicable) | see rows below | `find`/`wc -l` |
| Page components (`client/src/pages/**/*.jsx`) | 45 | `find client/src/pages -name '*.jsx' \| wc -l` = 45 |
| Components (`client/src/components/**/*.jsx`) | 11 | `find … \| wc -l` |
| Hooks files (`client/src/hooks`) | 3 (`useAuth.js`, `useMessages.js`, `useProfiles.js`) | `ls` |
| Utils files | 7 (`completeness`, `cv`, `email`, `format`, `labels`, `matching`, `roles`, `scheduling` = 8 files listed in `ls`; report as 8) | `ls client/src/utils` |
| Migrations (`supabase/migrations/*.sql`) | 34 | `ls \| wc -l` |
| SQL lines (all migrations) | 3,934 | `cat supabase/migrations/*.sql \| wc -l` |
| Git commits | 42 | `git log --oneline \| wc -l` |
| Test files (`*.test.*`/`*.spec.*`) | 0 | `find` |
| `CREATE POLICY` occurrences across migrations | 164 (includes later replace/drop-recreate migrations; not = live distinct policy count) | `grep -rh` |
| `CREATE TABLE` definitions across migrations | 34 definitions; 34 distinct public tables (see §4; includes `interview_reminders` and 5 `alumni_*` tables added later) | grep |
| Distinct `CREATE TRIGGER` names | 31 names listed in audit pass | grep |

Note on counts: the October audit (`docs/AUDIT_REPORT.md`) counted 34 tables and 27
SECURITY DEFINER functions at that time; later migrations added functions
(`guard_users_privileged_columns`, `sync_placement_on_status`,
`current_account_status`, own-profile completeness RPC). This report states counts
as "at audit time" where the audit is the source, and the measured migration/
policy occurrences above where measured on 26 Dec 2026. Live policy/function
counts in the cloud database were [TODO: not verified] (no cloud query was run).

## 2. Tech stack with versions (`client/package.json`, 26 Dec 2026)

| Layer | Technology | Version in `client/package.json` |
| --- | --- | --- |
| Frontend framework | React / React DOM | `^19.2.8` |
| Build tool | Vite + `@vitejs/plugin-react` | Vite `^8.2.2`; plugin `^6.1.0` |
| Routing | `react-router-dom` | `^7.18.3` |
| Backend-as-a-service client | `@supabase/supabase-js` | `^2.112.4` |
| Forms | `react-hook-form` | `^7.87.0` |
| Icons | `lucide-react` | `^1.38.0` |
| Charts | `recharts` | `^3.10.1` |
| CSS | Tailwind CSS via `@tailwindcss/vite` | `^4.3.3` |
| Component library | DaisyUI | `^5.7.22` |
| Linter | `oxlint` (script: `npm run lint` → `oxlint`) | `^1.79.0` |
| Language/types | JavaScript (JSX), no TypeScript in client; `@types/*` present as devDeps | — |
| Database | PostgreSQL on Supabase cloud (major 17 per `supabase/config.toml` `[db] major_version = 17`) | — |
| Edge functions | Supabase Edge Functions (Deno), `supabase/functions/` | `@supabase/supabase-js@2`, `resend@4.0.0` (`deno.json`) |
| Email | Resend | via edge function |
| Scheduling | `pg_cron` + `pg_net` (hourly) | `supabase/cron-setup*.sql` |
| Hosting (frontend) | Vercel, SPA rewrite (`client/vercel.json`: all paths → `/index.html`) | — |
| CI | GitHub Actions (`.github/workflows/ci.yml`) | `actions/checkout@v4`, `actions/setup-node@v4`, Node 22 |

Original planning doc (§28) proposed Node/Express + MySQL + Cloudinary; the
implemented system differs (see §10). The report must describe the implemented
stack, and may note the planning deviation honestly.

## 3. Roles and routes (`client/src/App.jsx`, `client/src/utils/roles.js`)

Roles (`user_role` enum): `ADMIN`, `STUDENT`, `ALUMNI`, `RECRUITER`, `FACULTY`.
Self-registerable (`REGISTERABLE_ROLES`): STUDENT, ALUMNI, RECRUITER, FACULTY.
ADMIN is never self-registerable (UI excludes it; DB allowlist enforces it).
Role homes: `/admin/dashboard`, `/student/dashboard`, `/alumni/dashboard`,
`/recruiter/dashboard`, `/faculty/dashboard`.

| Group | Routes (from `App.jsx`) |
| --- | --- |
| Public | `/`, `/login`, `/register`, `/forgot-password`, `/reset-password`, `/verify-email`, `/account-status` |
| Student+Alumni (shared under `ProtectedRoute`) | `/jobs`, `/jobs/:id` |
| Student | `/student/dashboard`, `/student/applications`, `/student/profile`, `/student/interviews`, `/student/events` |
| Alumni | `/alumni/dashboard`, `/alumni/jobs/new`, `/alumni/applications`, `/alumni/jobs/:jobId/applicants` (reuses recruiter `ApplicantsPage`), `/alumni/applicants/:applicationId` (reuses `ApplicantDetailPage`), `/alumni/referrals`, `/alumni/profile` |
| Recruiter | `/recruiter/dashboard`, `/recruiter/company`, `/recruiter/jobs`, `/recruiter/jobs/new`, `/recruiter/jobs/:jobId/edit`, `/recruiter/jobs/:jobId/applicants`, `/recruiter/applicants/:applicationId`, `/recruiter/campus` |
| Faculty | `/faculty/dashboard`, `/faculty/profile`, `/faculty/students`, `/faculty/students/:studentId`, `/faculty/events`, `/faculty/reports` |
| Admin | `/admin/dashboard`, `/admin/users`, `/admin/jobs`, `/admin/companies`, `/admin/applications`, `/admin/interviews`, `/admin/events`, `/admin/reports`, `/admin/analytics`, `/admin/campus` |
| All roles | `/messages`, `/messages/:conversationId`, `/notifications` |
| Catch-all | `*` → redirect `/` |

Pages per role (files under `client/src/pages/`): student 5, alumni 5,
recruiter 7, faculty 6, admin 10, auth 5, shared/top-level: `HomePage`,
`MessagesPage`, `MessageThreadPage`, `NotificationsPage`, `AccountStatusPage`,
jobs 2 (`JobsPage`, `JobDetailsPage`). Total page files = 45.
All post-login pages are lazy-loaded (`React.lazy` + `Suspense`); pre-login
shell pages are eager imports (`App.jsx:7-18`).

## 4. Database tables (34 distinct; purpose + key columns)

Initial schema (`20260831000001_initial_schema.sql`) created 28 tables; later
migrations added `interview_reminders` and `alumni_education`,
`alumni_experience`, `alumni_projects`, `alumni_skills`, `alumni_cvs`
(alumni profile parity). Audit states RLS enabled on all 34 tables.

| Table | Purpose | Key columns |
| --- | --- | --- |
| `users` | Identity + role/status for every account | `id` (= `auth.users.id`, PK/FK cascade), `email` unique, `name`, `role user_role` default STUDENT, `status user_status` default PENDING, `is_verified` |
| `students` | Student profile | `user_id` unique FK→users, `student_id` unique, `department`, `program`, `batch` (later renamed/filtered via `session` — see fix migration `20260831000018`), `cgpa numeric(4,2)`, `phone`, `profile_photo`, social URLs, `bio` |
| `alumni` | Alumni profile base | `user_id` unique, `student_id`, `graduation_year`, `department`, `current_company`, `current_position`, `industry`, `linkedin_url`, `bio`, `is_verified` |
| `alumni_education`, `alumni_experience`, `alumni_projects`, `alumni_skills`, `alumni_cvs` | Alumni parity sub-tables (mirror of student sub-tables) | `alumni_id` FK + same field families as student equivalents |
| `companies` | Employer organisations | `name`, `logo`, `industry`, `website`, `location`, `description`, `company_size`, `verification_status` (PENDING default), `created_by` FK→users |
| `recruiters` | Recruiter ↔ company link | `user_id` unique, `company_id` FK→companies (set null), `designation`, `is_verified` |
| `faculty` | Faculty profile | `user_id` unique, `department`, `designation`, `employee_id` unique |
| `jobs` | Job / internship postings | `company_id`, `posted_by` FK→users restrict, `source_type` (ADMIN/RECRUITER/ALUMNI), `title`, `description`, `responsibilities`, `requirements`, `employment_type`, `location`, `salary_min/max`, `vacancy_count`, `deadline`, `status job_status` default DRAFT, `verification_status` |
| `cvs` | Student CVs | `student_id` FK cascade, `cv_type` (UPLOADED/ONLINE), `title`, `file_path`, `content jsonb`, `is_default`, `version` |
| `applications` | Applications (student and alumni) | `job_id`, `student_id`, `applicant_user_id` (alumni path, added in `20260831000006`), `cv_id`, `cover_letter`, `status application_status` default APPLIED; unique `(job_id, student_id)` |
| `interviews` | Scheduled interviews | `application_id` FK cascade, `scheduled_by`, `interview_date`, `start_time`, `end_time`, `venue`, `meeting_link`, `notes`, `status interview_status` |
| `skills` | Shared skill vocabulary | `name` unique |
| `student_skills` | Student↔skill join | `student_id`, `skill_id`, unique pair |
| `education`, `projects`, `experience` | Student profile sections | `student_id` FK cascade + section fields (degree/institution/field/gpa; title/description/link; role/company/dates/is_current) |
| `conversations`, `conversation_members`, `messages` | One-to-one messaging | members: unique `(conversation_id,user_id)`, `last_read_at`; messages: `conversation_id`, `sender_id`, `body`, `status SENT/READ`, optional `job_id`/`application_id` context |
| `notifications` | In-app notifications | `user_id`, `title`, `message`, `type` (free text), `is_read` |
| `events`, `event_registrations` | Career events + registrations | events: type, `starts_at/ends_at`, venue, organizer, capacity, deadline; registrations: `event_id` + `student_id`, unique pair, status REGISTERED/CANCELLED/ATTENDED |
| `recommendations` | Faculty recommendations | `faculty_id` (users FK), `student_id`, job reference (see migration) |
| `referrals` | Alumni referrals | alumnus, referred student, job, status SENT/ACCEPTED/DECLINED |
| `job_reports` | Spam/abuse reports on jobs | reporter, job, reason fields (see migration) |
| `campus_recruitment` | Campus drive requests | company/recruiter, eligibility `jsonb`, status |
| `placements` | Selection outcome records | `application_id` unique (added `20261223000001`), student/company/job snapshot fields, nullable candidate handling per that migration |
| `audit_logs` | Audit trail (written by email trigger; admin-action coverage partial) | actor/action/target fields per migration |
| `email_logs` | Email send log | `type`, `to_email`, `email_id`, `status`, `error`, written by `send-email` |
| `interview_reminders` | Reminder dedupe ledger | `interview_id`; one row prevents duplicate reminder notifications |

## 5. Enums (`20260831000001_initial_schema.sql`)

| Enum | Values |
| --- | --- |
| `user_role` | ADMIN, STUDENT, ALUMNI, RECRUITER, FACULTY |
| `user_status` | PENDING, ACTIVE, SUSPENDED |
| `company_verification` | PENDING, VERIFIED, REJECTED |
| `job_source` | ADMIN, RECRUITER, ALUMNI |
| `job_status` | DRAFT, PENDING_APPROVAL, PUBLISHED, REJECTED, CLOSED, EXPIRED |
| `employment_type` | FULL_TIME, PART_TIME, CONTRACT, INTERNSHIP |
| `application_status` | APPLIED, UNDER_REVIEW, SHORTLISTED, INTERVIEW_SCHEDULED, SELECTED, REJECTED, WITHDRAWN, EXPIRED |
| `interview_status` | SCHEDULED, COMPLETED, CANCELLED, NO_SHOW |
| `cv_type` | UPLOADED, ONLINE |
| `message_status` | SENT, READ |
| `event_type` | JOB_FAIR, CAREER_FAIR, SEMINAR, WORKSHOP, INTERNSHIP_FAIR, RECRUITMENT |
| `registration_status` | REGISTERED, CANCELLED, ATTENDED |
| `referral_status` | SENT, ACCEPTED, DECLINED |

## 6. RLS summary (per audit PASS 2 + later migrations)

- RLS enabled on all 34 public tables (audit).
- Access model: own-row policies (`user_id = auth.uid()` / `my_student_id()`),
  role policies via `get_user_role()`, admin-manage policies; published jobs and
  verified companies are readable more broadly; `events`/`skills` have public
  read (reference data). Notable: `audit_logs`, `email_logs`,
  `interview_reminders` are policy-less by design (service-role only).
- `get_user_role()` returns the role **only for ACTIVE accounts**
  (`20261221000001_enforce_account_status.sql:52-60`); `my_student_id()` /
  `my_company_id()` likewise ACTIVE-only. `users` own-row SELECT intentionally
  remains readable by non-ACTIVE users so the frontend can show the
  pending/suspended screen (`/account-status`).
- Anon SELECT grants are neutralised by RLS policies (audit).
- Storage (`storage.objects`, bucket `uploads`): owner-only select/insert/
  update/delete (`20260831000003_storage_policies.sql`), plus later
  recruiter/faculty/applicant read policies for CV review; sharing via signed URLs.
- Policy count measured: 164 `CREATE POLICY` occurrences across 34 migration
  files (later migrations drop/recreate). Live distinct count [TODO: not verified].

## 7. Triggers and functions (what they do)

| Function / trigger | Behaviour | Evidence |
| --- | --- | --- |
| `handle_new_user()` + `on_auth_user_created` | On `auth.users` insert, creates `public.users` row. Role from metadata passed through a **CASE allowlist** (STUDENT/ALUMNI/RECRUITER/FACULTY, else STUDENT) — closes A-01 signup escalation | `20261013000001_signup_role_allowlist.sql:6-18` |
| `guard_users_privileged_columns()` + `trg_users_protect_privileged` | BEFORE UPDATE OF role/status/is_verified: non-admins cannot change own `role`/`status`; only ADMIN, or FACULTY verifying a STUDENT, may change `is_verified`; null `auth.uid()` (SQL/service) allowed | `20261013000002_protect_users_privileged_columns.sql:18` |
| `profile_completeness(p_user_id)` + `guard_application_completeness()` + `trg_applications_guard_completeness` | Computes 9-item (student) / 8-item (alumni) completeness, `round()` percent; BEFORE INSERT on `applications` raises exception if score < 70 | `20261012000001_application_completeness_guard.sql:189-195`; mirror in `client/src/utils/completeness.js:56` (`PROFILE_COMPLETION_THRESHOLD = 70`) |
| `guard_job_status()`, `guard_company_verification()`, `guard_users_faculty_verify()`, `guard_admin_suspension()` | Restrict status/verification transitions by role (e.g. admin cannot suspend self/last ACTIVE admin) | migrations `20260831000008/10/11`, `20261221000001` |
| `set_updated_at()` + per-table `trg_*_updated_at` | Maintains `updated_at` on update | `20260831000001` |
| `notify_user(user,title,message[,type])` | Inserts into `notifications`; since `20261221000001` delivers **only to ACTIVE targets** | `20261221000001:91-100` |
| `notify_application_status_change()` + `trg_application_status_notification` | On application status change → notify applicant (+ email via `call_send_email`) | `20260831000014:25-85`, extended `20260831000015:283+` |
| `notify_interview_scheduled()` + trigger | On interview insert → notify applicant | `20260831000014:88-150` |
| `notify_job_approved()` + trigger | On job status → PUBLISHED → notify the **poster only** (recruiter/alumni). **No broadcast-to-students logic was found in the migrations read** — do not claim a job broadcast | `20260831000014:153-188` |
| `notify_application_submitted()` + `trg_application_submitted_email` | On new application → notify job owner + email | `20260831000015:82-134` |
| `notify_referral_created()`, `notify_recommendation_created()` + triggers | Referral → notify referred student; recommendation → notify student (in-app + email calls) | `20260831000015:139-278` |
| `notify_new_message()` + `trg_new_message_notification` | On message insert → notify other conversation participants | `20261009000001` (function body read) |
| `call_send_email()` (pg_net) | DB triggers call `send-email` Edge Function with service-role key; recipients derived from DB rows | `20260831000015`, `client/src/utils/email.js` comment |
| `sync_placement_on_status()` + `trg_applications_sync_placement` | Application → SELECTED inserts exactly one `placements` row (unique `uq_placements_application`); leaving SELECTED deletes it; backfills existing SELECTED rows | `20261223000001_placement_on_selected.sql:60-121` |
| `get_user_role()`, `current_account_status()`, `my_student_id()`, `my_company_id()`, `user_id_or_null()` | SECURITY DEFINER helpers used inside RLS policies; fixed `search_path` | `20260831000002`, `20261221000001` |
| `start_conversation`, `admin_start_conversation`, `mark_conversation_read`, `my_conversations` | SECURITY DEFINER RPCs that bypass RLS safely for conversation creation/unread counts; gated to ACTIVE accounts since `20261221000001` | `20260831000012`, `20261009000001`, `20261221000001:115+` |
| `profile_completeness` own-RPC | Later migration `20261223000002` adds an own-profile completeness RPC for the client | file exists; body not fully read — describe only as "own-profile RPC" [TODO: not verified — exact signature] |

Correction to task prompt: "job and event broadcasts" — **not verified**.
Verified: job-approval notification to the poster; no event-creation broadcast
trigger was found in the notification migrations read. Events notify via
registration flows in the UI. Report must say this honestly.

## 8. Storage bucket and policies

- Bucket `uploads`, **private** (`public = false`), created by seed migration
  `20261015000001_seed_uploads_bucket.sql` (`on conflict do nothing`) — fixes
  audit A-03 (bucket previously existed only in the live project, not in migrations).
- Policies (`20260831000003_storage_policies.sql`): owner-only CRUD where
  `bucket_id='uploads' AND owner = auth.uid()`; later migrations add
  recruiter/faculty/applicant read access for CV review.
- Client: CV upload + signed URLs via `storage.from('uploads')` (`utils/cv.js`);
  company logos are hotlinked URLs, not stored files (audit PASS 5).

## 9. Edge functions, cron, realtime, email

| Item | Detail |
| --- | --- |
| `send-email` (`supabase/functions/send-email/index.ts`, 174 lines) | POST only; authorisation = Bearer must equal `SUPABASE_SERVICE_ROLE_KEY` (constant-time compare); templates: verification, password_reset, interview_scheduled, interview_reminder, status_change, job_approval, application_submitted, referral_received, recommendation_received; logs to `email_logs`; sends via Resend (`npm:resend@4.0.0`) |
| Resend sender | `EMAIL_FROM` env; **falls back to `onboarding@resend.dev`** (Resend test domain — delivers only to the account owner's address). Real delivery requires a verified domain. Source: function header comment + `docs/EMAIL_DEPLOY_CHECKLIST.md` |
| `interview-reminders` (121 lines) | Finds SCHEDULED interviews within next 24h; dedupes via `interview_reminders` table; inserts `interview_reminder` notifications for ACTIVE users only; auth: `x-cron-secret`/`apikey`/Bearer vs `CRON_SECRET` or service-role key; fails closed (401) if unset |
| Cron | `pg_cron` + `pg_net`, job `interview-reminders-hourly`, schedule `0 * * * *` (hourly), `net.http_post` to the function URL (`cron-setup-production.sql` has the project ref filled; service key pasted at run time only, never committed) |
| Realtime | Supabase Realtime `postgres_changes` subscriptions: notifications (`useProfiles.js:192-229`, channel per user) and messages/conversations (`useMessages.js:45-73`, thread `:149-170`); channels cleaned up with `removeChannel` |
| Email flow (verified design) | DB trigger → `call_send_email()` (pg_net, service-role) → `send-email` Edge Function → Resend → row in `email_logs`. Browser never calls `send-email` directly (`utils/email.js` is a deliberate no-op stub, B-03) |
| Rate limiting | No app-level limiter; submit buttons disabled in-flight + DB unique constraints; Supabase Auth dashboard rate limits are the baseline (`docs/RATE_LIMITS.md`) |

## 10. CI, deployment, git history, audit status

- CI (`.github/workflows/ci.yml`): on push + pull_request, ubuntu-latest,
  Node 22, `npm ci` → `npm run lint` → `npm run build` in `client/`.
- Deployment: frontend on Vercel with SPA rewrite (`client/vercel.json`);
  backend (Postgres, Auth, Storage, Edge Functions, Realtime, pg_cron) on
  Supabase cloud. Env: `VITE_SUPABASE_URL`, `VITE_SUPABASE_ANON_KEY` (client,
  `lib/supabase.js:1-11`); function secrets `RESEND_API_KEY`, `EMAIL_FROM`,
  `CRON_SECRET` (never committed).
- Git: 42 commits. First: `acbbca9 Implementation of niter-job-portal`
  (2026-09-15 in repo dates). Latest: `a0d9818 fix: update favicon to NITER
  logo…`. Notable history: notifications dropdown/delete, unread badges,
  realtime fixes, 70% gate (`ecc7f06`), planning/audit docs, security fixes
  S0-01…S0-09 (allowlist, FK indexes, bucket seed, CI, admin error states,
  alert() replacement, company dead-end), route code-splitting, stage tracker,
  faculty profile page, job repost/edit for closed jobs.
- Audit (`docs/AUDIT_REPORT.md`, Oct 2026): health scores Features 8,
  DB/security 6, Frontend 7, UX 8, Performance/deployment 6, Vision 7 (/10).
  Critical A-01 (signup ADMIN escalation) — **fixed** `20261013000001`.
  A-02 (missing FK indexes) — fixed `20261014000001`. A-03 (bucket not in
  migrations) — fixed `20261015000001`. A-04 (no tests/CI) — **partially fixed**:
  CI exists; automated tests still absent (0 test files).
- Post-audit fixes per planning doc §40/§41 and `docs/PROJECT_STATUS_AUDIT.md`
  references: B-01 status enforcement, B-04 placements on SELECTED, B-05 admin
  list errors, B-06 route code splitting, B-08 profile-load error screen
  implemented; B-02/B-03 (email deliverability, edge-function auth) code-complete
  pending operator secrets; manual/browser QA per `docs/QA_TEST_PLAN.md` still
  outstanding. **Nothing is live-browser-verified in this report.**
- Still open (planning doc + implementation plan): dedicated internship flow
  (posted via job type), application withdraw UI for students (WITHDRAWN exists
  in enum/labels and alumni can withdraw; student withdraw button listed as
  missing in implementation plan S1-04 — [TODO: not verified in current student page]),
  saved jobs, job alerts, public company pages, reports CSV export, interview
  feedback/offers, mentorship, notification preferences, bulk import, certificates,
  CV builder, photo upload UI, AI matching (Phase 3).

## 11. Lint/build run (executed 26 Dec 2026, see Chapter 7 for full record)

- `npm run lint` (oxlint): exit 0; **54 warnings, 0 errors** (mostly
  `react(set-state-in-effect)`, plus `incompatible-library`, `purity`, `refs`,
  `exhaustive-deps`, one `no-unused-vars`).
- `npm run build` (Vite 8.2.2): **success in 597 ms**; 2,513 modules;
  code-split route chunks (largest: `PieChart-*.js` 372.67 kB, `index-*.js`
  284.75 kB, `useAuth-*.js` 217.55 kB); CSS 154.48 kB. Full chunk list in
  Chapter 7, Table 6.1 discussion.

## 12. Explicitly not verified (5+ facts)

1. Live cloud state (deployed migrations, policies, cron runs, secrets) — no
   cloud query was run; only repo files were read.
2. Email deliverability (Resend domain verification status, `EMAIL_FROM` value).
3. Whether the hourly cron job is actually active in the live project
   (`cron.job_run_details` not inspected).
4. Exact body/signature of the own-profile completeness RPC (`20261223000002`).
5. Student withdraw button presence in the current `ApplicationsPage.jsx`
   (implementation plan lists it missing; alumni withdraw verified instead).
6. Live bundle/performance in production and visual contrast (audit: not verified).
7. Referral/recommendation exact column lists (summarised from schema head only).
