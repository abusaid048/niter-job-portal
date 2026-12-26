# NITER Job Portal — Complete Project Status Audit

**Audit date:** 2026-12-21 · **Type:** Read-only (no source, config, migration, or doc files modified)
**Scope:** `client/`, `supabase/`, `docs/`, root planning file, `.github/workflows/`
**Method:** Full source inspection + `npm run lint` + `npm run build` executed in `client/`. No live
Supabase project, browser session, or production data was accessed, so nothing that depends on
deployed back-end *behavior* is marked as live-verified. **Exception (updated 2026-12-21):**
migration *deployment* was verified afterwards via `supabase migration list` — all 30 local
migrations match the remote database (none pending, none remote-only), including
`20261013000001`–`20261017000001`. That verifies applied migration history only; it does not
verify runtime behavior, which still needs the manual tests in §12.

> **How to read the statuses.** *COMPLETED* here means the full code path (UI → Supabase client →
> DB trigger/policy/function, where applicable) is present in the repo, is internally consistent,
> and the client still builds and lints clean. It does **not** mean it was clicked through in a
> browser against the live project — see §12 for the manual test list. *IMPLEMENTED BUT NOT
> VERIFIED* = code exists but a link in the chain cannot be proven from the repo (cron, realtime,
> email delivery, dashboard config) or needs a live manual test. Migration *deployment* itself is
> now Verified (§7, §9, §11). This report supersedes the feature claims in
> `docs/AUDIT_REPORT.md` (Oct 2026) where the two disagree; several Sprint-0/Sprint-1 fixes from
> that audit have since landed (see §8, "fixed since last audit").

---

## 1. Project Overview

| Item | Finding |
|---|---|
| Product | University career & recruitment portal for NITER students, alumni, recruiters, faculty/career advisors, admins (planning §1–2) |
| Frontend | React 19 + Vite 8 + React Router 7 + Tailwind 4 + DaisyUI 5, `client/` (`client/package.json`) |
| Backend | **No custom server.** Supabase (PostgreSQL + Auth + Storage + Realtime + Edge Functions) is the entire backend. The Express/MySQL stack in planning §28 was replaced by Supabase |
| State | React Context (`AuthProvider`) + local state/hooks. `zustand` is a declared dependency with **zero imports** |
| Deploy | Vercel SPA (`client/vercel.json` rewrite) + Supabase cloud project `jbykthdducpsyirztatq` (per `docs/EMAIL_DEPLOY_CHECKLIST.md`) |
| Size | ~15,800 lines in `client/src` (50 pages/components), 30 SQL migrations, 4 edge functions |
| Tests | **None.** Zero `*.test.*`/`*.spec.*` files, no test script in `client/package.json`. CI (`.github/workflows/ci.yml`) runs only lint + build |

## 2. Existing Architecture

```
client/src/
  App.jsx                  Route table (46 paths), role-nested ProtectedRoute groups
  context/AuthProvider.jsx Supabase Auth session + public.users profile load
  hooks/                   useAuth, useProfiles (student/alumni/recruiter/company), useMessages (conversations, threads, notifications, realtime)
  lib/supabase.js          createClient from VITE_SUPABASE_URL / ANON_KEY
  components/              auth, layout (DashboardLayout 658 lines), jobs, interviews, admin, recruiter, ui (LoadingScreen only)
  pages/                   5 auth, Home, jobs (2), student (5), alumni (5), recruiter (7), faculty (6), admin (10), shared messages/notifications
  utils/                   roles, labels, format, cv (signed URLs), email (send-email invoke), matching, scheduling
supabase/
  migrations/              30 files: schema → RLS → storage → module supports → phase-2 → notification/email triggers → Sprint-0 fixes (20261013–20261017)
  functions/               send-email, interview-reminders, process-approval (dead), validate-upload (dead)
  cron-setup*.sql          pg_cron hourly interview-reminder invocation
```

- **Authorization is split:** frontend route guards (`ProtectedRoute`, role from `public.users`)
  plus Postgres RLS (112 policies across 34 RLS-enabled tables), `SECURITY DEFINER` helper
  functions (`get_user_role()`, `my_student_id()`, `my_company_id()`), and guard triggers
  (job publish = admin only, company verification = admin only, users privileged columns,
  faculty verify, 70% completeness gate).
- **Realtime:** `useMessages.js` subscribes to conversations/threads/notifications. DashboardLayout
  and pages each mount their own hook instances (duplicate channels/fetches — prior audit finding,
  still true).
- **Email:** two parallel paths — DB triggers calling `call_send_email()` via pg_net
  (migration `20260831000015`), and client `utils/email.js` invoking the `send-email` edge
  function directly. These two paths disagree with each other (see B-03).

## 3. Original Project Requirements

Source: `NITER_Job_Portal_Project_Planning.md` §§1–41 (plus `docs/IMPLEMENTATION_PLAN.md` PASS 1).

- **Roles:** Admin, Student, Alumni, Recruiter, Faculty/Career Advisor (§2) — all five implemented.
- **Phase 1 MVP (§3):** register/login, JWT auth, RBAC, all five profiles, CV upload, job posting,
  internship posting, job search/filter, application + tracking, admin approval, applicant
  management, shortlisting, interview scheduling, faculty/student verification, notifications,
  admin dashboard.
- **Phase 2 (§3):** alumni job posting, alumni referral, faculty recommendation, career events,
  campus recruitment, job matching, profile completeness, job reporting, analytics, placement stats.
- **Phase 3 / future (§3, §34):** AI recommendation, CV–job matching, skill-gap, AI CV feedback — explicitly post-MVP.
- **Core workflow (§5, §37):** register → verify → profile+CV → recruiter/company → job →
  admin approval → published → apply → screen → shortlist → (faculty recommendation) → interview →
  selected/rejected → placement record.
- **Business rules (§22, §33):** unique email/student ID, one application per student per job,
  no publishing without approval, expired jobs stop accepting applications, alumni posts need
  approval, user lifecycle Pending → Approved / Rejected / Suspended.
- **Explicitly out of scope for v1 (§4):** video interviews, payments, social feed, AI CV generator.

The planning file's own §40 status table (Oct 2026 audit) marks most modules "Done" but flags
"Notifications + email: Partial", "Security/RLS: Partial (Critical A-01)", "Deployment: Partial".
This audit re-checks those claims against current code.

## 4. Completed Features

Code-complete end-to-end, build+lint green (live browser/DB confirmation still pending for all — §12):

- **Registration** for STUDENT/ALUMNI/RECRUITER/FACULTY with role dropdown excluding ADMIN
  (`client/src/pages/auth/RegisterPage.jsx`, `client/src/utils/roles.js:18`, `AuthProvider.signUp`),
  now backed by the server-side role allowlist migration (see §9/§10).
- **Login / logout / session persistence** (`AuthProvider.jsx`, `LoginPage.jsx` role-home redirect,
  `DashboardLayout` sign-out).
- **Frontend RBAC:** `ProtectedRoute` role checks per route group (`App.jsx:66-236`), session+role
  loading screen, redirect to `/login` with `state.from`.
- **Student profile:** personal/social/education/skills/experience/projects/CV sections, confirm
  deletes, flash feedback, completeness checklist (`pages/student/StudentProfilePage.jsx`, 1,385 lines;
  `hooks/useProfiles.js`).
- **Alumni profile parity** on separate `alumni_*` tables (`pages/alumni/AlumniProfilePage.jsx`, migration `…00017`).
- **Recruiter + company profile:** view/edit modes, read-only verification badges, graceful
  unlinked-company state — the old "Create Company Profile" dead-end throw is now behind the
  `hasCompany` branch (`pages/recruiter/CompanyProfilePage.jsx:239,330,408`).
- **Faculty profile page** (`/faculty/profile`, added after the Oct audit, commit `b598528`).
- **Profile completeness + 70% apply gate:** UI checklist mirrored exactly by DB trigger
  `trg_applications_guard_completeness` (`20261012000001_…sql`), friendly error mapping in
  `JobDetailsPage.jsx` (`/70% complete/i` → message).
- **Dashboards:** student (stats, checklist, recent apps/interviews/recommendations), alumni,
  recruiter (stats + `DashboardLists`), faculty, admin (counts + pending queues) — all real pages,
  no placeholders in live routes.
- **Job posting lifecycle:** DRAFT → PENDING_APPROVAL → PUBLISHED → CLOSED for recruiters
  (`JobFormPage`, `RecruiterJobsPage`, edit/reopen closed jobs commit `ba99a83`) and alumni
  (`AlumniJobFormPage`, `AlumniDashboardPage` submit-for-approval).
- **Job approval:** admin transitions (`AdminJobsPage`) + DB trigger `guard_job_status`
  (only ADMIN may set PUBLISHED, `20260831000004_…sql:103-117`) + `notify_job_approved` trigger.
- **Job details page** with company, salary, deadline, requirements, report-a-job flow.
- **Apply flow:** student (with CV select) and alumni (`applicant_user_id`), duplicate-apply
  `23505` handling, deadline check (`JobDetailsPage.jsx`).
- **Application tracking + stage tracker** (commit `54e58ae`, `ApplicationsPage.jsx` dots pipeline
  Applied→Under Review→Shortlisted→Interview→Selected) and **withdraw application**
  (`update({status:'WITHDRAWN'})` in `ApplicationsPage.jsx` — landed after the Oct audit).
- **Applicant management:** filters, per-row + bulk status changes, applicant detail with CV
  review and decision (`ApplicantsPage.jsx` 581 lines, `ApplicantDetailPage.jsx`), reused for alumni-posted jobs.
- **Interview scheduling:** single + bulk modals (`InterviewModal`, `BulkInterviewModal`),
  meeting-link/venue/notes, status flow to COMPLETED/CANCELLED/NO_SHOW labels.
- **Faculty verification UI + recommendation:** verify/unverify and recommend from
  `FacultyStudentReviewPage.jsx`; recommendations notify the student (migration `…00015` §6).
- **Admin pages (10):** dashboard, users, jobs, companies, applications, interviews, events,
  reports, analytics, campus (`pages/admin/*`) — companies verification, campus approval, events
  CRUD all wired to real queries.
- **Career events (student):** browse, register with duplicate handling, cancel
  (`pages/student/EventsPage.jsx`); faculty/admin event CRUD.
- **Alumni referrals:** submit/track flow (`AlumniReferralsPage.jsx`), student notification trigger.
- **Job reporting:** student report with duplicate-open guard, admin handling (`…00013`).
- **In-app notifications:** DB `notify_user` triggers, bell + dropdown + full page, mark-read,
  owner-only delete + clear-all, realtime updates (migrations `…00014`, `20261009–20261011`).
- **CI:** `.github/workflows/ci.yml` runs `npm ci`, lint, build on push/PR (exists since Sprint 0;
  local execution of the same commands passes — §11).

## 5. Partially Completed Features

| Feature | What exists | What is missing |
|---|---|---|
| Job search filters | Keyword (title/company/location/department/skills), employment type, department, experience (`JobsPage.jsx:36-51`) | Planning §8 salary-range, deadline, remote/location structured filters |
| Internship posting | `INTERNSHIP` employment type exists and is filterable (`utils/labels.js:52-57`) | No dedicated internship board/flow/stats (planning Phase-1 item still open in §3) |
| Alumni events | Alumni dashboard lists upcoming events (`AlumniDashboardPage.jsx:215`) | Alumni **registration** — `event_registrations` is student-keyed; alumni are view-only |
| Faculty verification | `is_verified` flag + verify/unverify UI | `users.status` (PENDING default) is never enforced anywhere — see B-02 |
| Placement statistics | Reports/analytics read `placements` with department/company charts | `placements` is **never inserted** anywhere (zero INSERTs in client + migrations) → stats are permanently empty (B-05) |
| Campus recruitment | Recruiter request form stores `eligibility` jsonb; admin sees criteria (`CampusRecruitmentPage.jsx:185`, `AdminCampusPage.jsx:64`) | Eligibility is displayed but never enforced/matched against students |
| Job matching (Phase 3 seed) | `calculateSkillMatch()` percentage in `JobCard.jsx:13` (skill-set overlap) | No scoring/recommendations engine, CV parsing, or skill-gap (Phase 3 by design) |
| Audit logging | `audit_logs` table; written by email-failure handler and dead `process-approval` fn | No admin-action logging (verify/publish/suspend) in the live client |
| Rate limiting | Button-disable audit documented in `docs/RATE_LIMITS.md`; Supabase Auth defaults | Dashboard Auth rate-limit settings + edge-function throttling are ops items, not in repo |
| Admin monitoring error states | `AdminApplicationsPage`/`AdminInterviewsPage` now show error + Retry (Sprint 0, commit `5d56b65`) | `AdminJobsPage.jsx:25`, `AdminCompaniesPage.jsx:29`, `AdminCampusPage.jsx:24`, `FacultyStudentsPage.jsx:23` still discard errors via `.then(({data})…)` → fake-empty lists on failure |
| Dark mode | DaisyUI themes configured (`index.css:3` `light --default, dark --prefersdark`) | No toggle UI anywhere (`data-set-theme` absent) |
| Public web presence | `/`, `/login`, `/register`, password pages | `/jobs` is behind STUDENT/ALUMNI guard; no public `/companies`, `/events`, `/about`, `/contact` (planning §26) |

## 6. Missing Features (planned, absent from codebase)

Verified absent by grep over `client/src` + migrations (not assumed from docs):

- **Verify-email resend** — `VerifyEmailPage.jsx` is static text (16 lines), no resend action.
- **Saved jobs / bookmarks / job alerts** — no `saved_jobs` table or UI.
- **Public company pages** — only `/admin/companies` exists; no `/companies` list/detail route.
- **Public job browsing for guests** — `/jobs` and `/jobs/:id` require STUDENT/ALUMNI (`App.jsx:66-74`).
- **Interview structured feedback** — only free-text `notes` in both interview modals; no rating/outcome fields.
- **Offer management** — no offer status/letter step after SELECTED (placements table has `offer_date` but nothing writes it).
- **Placement creation pipeline** — see §5/B-05.
- **Profile photo upload** — `students.profile_photo` column exists; zero UI/DB usage in client.
- **Notification preferences/opt-out** — no toggles or preference column.
- **Announcements/noticeboard, mentorship directory, bulk student import, certificates, CV builder/PDF export, per-skill faculty endorsement, event check-in UI** (`ATTENDED` status label exists, nothing sets it), **reports CSV/PDF export, FAQ/help/legal pages, Bangla i18n** — all absent.
- **Automated tests** — none (see §11). **Route code-splitting** — none (`App.jsx` statically imports all 40+ pages).

## 7. Implemented but Unverified Features

Code exists; runtime correctness still depends on live behavior that cannot be proven from the repo
(migration *deployment* is verified — see the Sprint-0 row):

| Feature | Code present | Why unverified |
|---|---|---|
| Password reset email | `resetPasswordForEmail` → `/reset-password` (`AuthProvider.jsx`) | Supabase Auth redirect-URL allowlist is dashboard config; template/SMTP not in repo |
| CV upload → recruiter download | Client 5 MB + PDF/DOCX validation (`StudentProfilePage.jsx:1251`), `uploads` bucket + cross-role read policies (migrations `…0004/…0006/…0008/20261015`) | Migrations deployed (**Verified**, §11); signed-URL (60 s) read behavior as recruiter/faculty still needs a live two-account test |
| Messaging + realtime notifications | `useMessages.js` channels, `start_conversation` RPC, unread counts (migrations `…00019`, `20261009…`) | Migrations deployed (**Verified**, §11); realtime publication behavior on the live project still unverified |
| Interview reminders | `interview-reminders` edge fn (24 h window, dedupe table) + `cron-setup-production.sql` with real project ref | Cron job must be created manually with the service-role key pasted at run time; `supabase/cron-setup.sql` still has `<YOUR_PROJECT_REF>`; no run history available offline |
| All Oct-2026 Sprint-0 DB fixes | Migrations `20261013*`–`20261017*` in repo | **Migration deployment: Verified.** `supabase migration list` (2026-12-21): all 30 local migrations match remote, none pending, none remote-only. Runtime behavior of the deployed objects still needs the §12 manual tests |
| Responsive UI | DaisyUI responsive grids/drawer in `DashboardLayout`, break-point classes on most pages | Visual/keyboard/contrast pass needs a browser (§12); several pages have zero `sm:/md:` classes (e.g. `AdminUsersPage`, `ApplicationsPage`) |
| Email (client path) | `utils/email.js` → `send-email` with valid template types | Resend domain/secret state is dashboard-only; code still sends `from: onboarding@resend.dev` (B-03) |

## 8. Bugs and Technical Issues

Fixed since the Oct-2026 audit (`docs/AUDIT_REPORT.md`) — verified in current code, listed so they
are not re-reported: **A-01** signup role escalation (allowlist migration + privileged-column guard),
**A-02** FK indexes (migration `20261014`), **A-03** `uploads` bucket seed (`20261015`),
**A-04-partial** CI workflow added, blocking `alert()` removed (zero `alert(` in src), admin
applications/interviews error states, company dead-end, `skills` insert hardening + placements
policy rename (`20261016`), faculty profile page, stage tracker, withdraw application.

Remaining issues, with evidence:

### B-01 — Suspended/Pending users are never blocked · **High**
- **Where:** `client/src/components/auth/ProtectedRoute.jsx` (checks role only),
  `client/src/context/AuthProvider.jsx` (loads `status`, never acts on it),
  `supabase/migrations/20260831000002_rls_policies.sql:7-12` (`get_user_role()` ignores status),
  `…00001_initial_schema.sql:36` (`status` defaults to `PENDING`).
- **Why:** Admin "approve/suspend" (`AdminUsersPage.jsx:71-88`) writes `users.status`, but every
  new user is `PENDING` and suspended users keep full UI + API access. The planning §33 lifecycle
  (Pending → Approved/Suspended) is cosmetic.
- **Expected:** PENDING/SUSPENDED sessions cannot use the portal (blocked at guard + RLS helpers).
- **Fix:** Enforce in `ProtectedRoute` + make `get_user_role()` (or a new `is_active_user()`)
  return null/raising for non-ACTIVE users in new migration; decide backfill for existing PENDING rows.

### B-02 — Email notifications are broken on the DB-trigger path · **High**
- **Where:** `supabase/migrations/20260831000015_email_notifications.sql` vs
  `supabase/functions/send-email/index.ts`.
- **Why:** (a) `get_edge_function_url()` defaults to `https://<your-project-ref>.supabase.co/…`
  placeholder and reads unset `app.service_role_key`/`app.edge_function_url` settings;
  (b) DB triggers send types `application_submitted`, `referral_received`, `recommendation_received`
  which are **not** in `send-email`'s template map → HTTP 400 `unknown email type`;
  (c) `send-email` sends `from: 'NITER Job Portal <onboarding@resend.dev>'` — Resend's test domain
  delivers **only to the account owner** (per `docs/EMAIL_DEPLOY_CHECKLIST.md`), so real
  applicants get nothing even when the client path succeeds.
- **Expected:** Every notification trigger produces a delivered email to the right user.
- **Fix:** Add the three missing templates (or map them), set `app.edge_function_url` +
  `app.service_role_key` via migration/Vault, verify a real Resend domain and change `from`.

### B-03 — `send-email` has no in-function authorization; DB helper granted to all authenticated users · **High**
- **Where:** `supabase/functions/send-email/index.ts` (no caller check),
  `20260831000015_…sql` (`GRANT EXECUTE … TO authenticated` on `call_send_email`),
  `supabase/config.toml` (`interview-reminders` has `verify_jwt=false` and likewise no auth check).
- **Why:** Any authenticated user (registration is open) can invoke email sending to arbitrary
  addresses; `interview-reminders` can be POSTed by anyone (damage limited by its dedupe table).
- **Expected:** Only service-role/DB triggers (send-email) and the cron (reminders) can invoke these.
- **Fix:** Verify JWT role/service key inside both functions; revoke `authenticated` EXECUTE on `call_send_email`.

### B-04 — Placement records are never created; placement stats are dead · **High**
- **Where:** reads in `FacultyDashboardPage.jsx:32`, `FacultyReportsPage.jsx:50`,
  `AdminReportsPage.jsx:76`, `AdminAnalyticsPage.jsx:58`; zero `insert` into `placements` in repo.
- **Why:** Phase-2 "employment/placement statistics" (planning §3, §18) render from a permanently
  empty table; SELECTED candidates never become placement records.
- **Expected:** Setting an application to SELECTED creates exactly one placement row.
- **Fix:** Trigger on applications status → SELECTED (idempotent, documented backfill) or explicit recruiter action.

### B-05 — Silent query failures remain on several list pages · **Medium**
- **Where:** `AdminJobsPage.jsx:25`, `AdminCompaniesPage.jsx:29`, `AdminCampusPage.jsx:24`,
  `FacultyStudentsPage.jsx:23`, `FacultyStudentReviewPage.jsx:29`, `CampusRecruitmentPage.jsx:170`
  (`.then(({ data }) => …)` discarding `error`).
- **Why:** A failed query renders as a legitimately empty list; admins/faculty can't tell "no data" from "broken".
- **Expected:** Error alert + retry, as already done in AdminApplications/AdminInterviews.
- **Fix:** Capture `error` state per page (same pattern as `AdminApplicationsPage.jsx:14,83-87`).

### B-06 — 1.42 MB single-chunk bundle, no code splitting · **Medium**
- **Where:** `npm run build` output `dist/assets/index-*.js` 1,420 kB (gzip 374 kB);
  `client/vite.config.js` (no `manualChunks`), `App.jsx` (all pages statically imported).
  Worse than the 1.29 MB recorded in the Oct audit.
- **Fix:** `React.lazy` per route + vendor/manual chunks (recharts split); target initial chunk < 400 kB.

### B-07 — Reminder cron install is manual and partly stale · **Medium**
- **Where:** `supabase/cron-setup.sql:16` still `<YOUR_PROJECT_REF>`; `cron-setup-production.sql`
  has the real ref but requires pasting `<YOUR_SERVICE_ROLE_KEY>` in the dashboard.
- **Why:** If the SQL was never run (or the key rotated), reminders silently never fire; nothing in-repo proves `cron.job_run_details` is green.
- **Fix:** Run §7 checklist; confirm hourly successful runs; delete or fix the stale `cron-setup.sql`.

### B-08 — Profile-load failure can strand a logged-in user on a permanent loading screen · **Medium**
- **Where:** `AuthProvider.jsx` `loadProfile()` ignores the query error and sets profile `null`;
  `ProtectedRoute.jsx:13-15` renders `<LoadingScreen/>` forever while `session && !role`
  (same pattern in `HomePage.jsx`).
- **Why:** A missing `public.users` row (e.g. aborted signup trigger) = infinite spinner, no error, no sign-out path.
- **Fix:** Track profile-error state; render an error/sign-out screen instead of loading.

### B-09 — Dead edge functions; `validate-upload` targets non-existent buckets · **Medium (Low impact)**
- **Where:** `supabase/functions/process-approval/index.ts`, `validate-upload/index.ts` — zero callers
  in client/migrations. `validate-upload` allows buckets `cvs/photos/logos/events`; the app's only
  bucket is `uploads`, so even if wired it would mis-validate.
- **Fix:** Wire up with correct bucket rules or delete both functions (PA-09 in planning §42).

### B-10 — `.env` tracked in git; `.env` missing from ignore rules · **Low**
- **Where:** `git ls-files` includes `client/.env` (URL + anon key — public by design, so low
  immediate risk); `client/.gitignore` has no `.env` entry.
- **Why:** Any future secret added to this file is committed by default.
- **Fix:** Add `.env` to `.gitignore`, `git rm --cached`, keep `.env.example` as the template.

### B-11 — Dead code & lint debt · **Low**
- `zustand` dependency unused; `DashboardPlaceholder.jsx` + empty `placeholderDashboards` map
  (`App.jsx:50-52,238-248`) never registers a route; `console.log` at `hooks/useMessages.js:69`;
  unused imports/declarations (`RecruiterDashboardPage.jsx:20-30,104,132`,
  `DashboardLists.jsx:1,6`). Lint passes with **59 warnings** (mostly `set-state-in-effect`,
  `purity` Date calls, `incompatible-library` react-hook-form) — no errors.
- Double-nested `ProtectedRoute` for student/alumni routes (`App.jsx:66-171`) is harmless noise.
- Duplicated UI kit (`Section`/`Flash`/`Field`/`ConfirmDialog` copy-pasted across the three big
  profile pages; `timeAgo` duplicated) — maintainability, not correctness.

### B-12 — Documentation drift · **Low**
- Planning §44 Sprint-0/1 checkboxes are all unchecked although S0-01…S0-10, S1-01, S1-02 (and
  withdraw) are committed; §40 still calls A-01 "open" though the fix migration is in-repo.
- `supabase/migrations/README.md` stops at `…00013`; migration number `…00016` is missing (harmless).
- Prior-audit items **not re-verified** in this pass (treat as unverified, not confirmed):
  `notifications.type` free-text (no CHECK found in spot grep), CGPA/phone free-text validation.

## 9. Database and Supabase Audit

Repo-side inspection of all 30 migrations. **Migration deployment: Verified** (2026-12-21,
`supabase migration list`: 30/30 local = remote, including `20261013*`–`20261017*`); live
object *behavior* was not accessed/queried:

| Check | Result |
|---|---|
| Tables | 34 created (`users, students, alumni, recruiters, faculty, companies, jobs, applications, cvs, education, experience, projects, skills, student_skills, alumni_*, interviews, messages, conversations(+members), notifications, events, event_registrations, recommendations, referrals, job_reports, campus_recruitment, placements, audit_logs, email_logs, interview_reminders`) |
| RLS | Enabled on all 34 tables; 112 `CREATE POLICY` statements |
| Policy-less tables | `audit_logs`, `email_logs`, `interview_reminders` — RLS on, no policies = service-role only (intended) |
| Helper functions | `get_user_role`, `my_student_id`, `my_company_id`, `start_conversation`, `my_conversations`, `profile_completeness`, etc. All `SECURITY DEFINER` functions set `search_path` (verified — none missing) |
| Guard triggers | Only admin publishes jobs; only admin changes company verification; users privileged columns (`role/status/is_verified`) protected (`20261013…02`); faculty-verify guard; 70% completeness on application INSERT |
| Constraints | Unique email, student/employee IDs; unique application per (student, job) and (alumni, job); job/application/interview status enums |
| Indexes | 31 indexes; Sprint-0 migration `20261014` adds the missing FK indexes (profile, interviews, recommendations, referrals, events, alumni_*) — **applied to cloud: Verified** (`supabase migration list`, 2026-12-21) |
| Storage | Private `uploads` bucket (seed in `20261015`); owner policies + recruiter/faculty/admin/alumni cross-read policies (migrations `…0004/…0006/…0008/20261011`); client enforces 5 MB + PDF/DOCX before upload |
| Email triggers | Present but broken end-to-end — see B-02/B-03 |
| Gaps | No `saved_jobs` table; no placement-creation trigger; migration sequence gap `…00016`; `supabase/config.toml` checkouts (`config.toml.old`, `.branches/`, `snippets/`) are clutter, not config |

**Planning §19/§21 vs reality:** the planned entity list is fully covered (plus `audit_logs`,
`email_logs`, `interview_reminders`, `conversation_members`); storage is Supabase Storage, not
Cloudinary/MySQL — an intentional, documented migration (planning §40).

## 10. Security Audit

| Area | Status | Evidence |
|---|---|---|
| **Signup privilege escalation (old A-01)** | **Allowlist migration deployed — Verified; runtime exploit test still pending** | `20261013000001_signup_role_allowlist.sql`: `handle_new_user()` CASE-allowlists STUDENT/ALUMNI/RECRUITER/FACULTY, defaults STUDENT; `supabase migration list` confirms it is applied remotely. *Manual confirmation still required (§12.1):* attempt crafted `signUp({"role":"ADMIN"})` and confirm a STUDENT row — the finding is not marked resolved until that test passes |
| **Self-escalation via profile update** | Fixed in repo | `20261013000002_…sql` trigger blocks non-admin `role`/`status` changes and non-faculty `is_verified` changes on own `users` row |
| **Account status enforcement** | **Broken (B-01)** | PENDING/SUSPENDED ignored by UI guard and RLS helpers |
| Passwords | OK | Supabase Auth (hashed by provider); client enforces ≥8 chars at register (`RegisterPage.jsx:125`); `config.toml` minimum is 6 — dashboard may differ, unverified |
| Job publish / company verify bypass | OK (repo) | DB guard triggers require ADMIN; alumni/recruiter inserts start DRAFT/PENDING |
| Completeness bypass | OK (repo) | DB trigger rejects <70% applications; PostgREST direct-insert cannot skip it |
| Storage | OK (repo) | Private bucket, owner-scoped writes, role-scoped reads, 60 s signed URLs client-side |
| Edge functions | **Weak (B-03)** | No in-function authz on `send-email`; `interview-reminders` `verify_jwt=false`, no secret check; `validate-upload`/`process-approval` dead but `process-approval` accepts caller-supplied `performed_by` (spoofable audit rows) if ever deployed/invoked |
| Secrets in repo | Mostly OK | No secrets in code (env via `import.meta.env`); `client/.env` tracked contains only URL+anon key (B-10). **Check:** `cron-setup-production.sql` comments and local-dev block contain a literal service-role JWT example — confirm it is a demo/invalid key and rotate if real |
| Rate limiting | Partial | Documented baseline (`docs/RATE_LIMITS.md`); dashboard Auth limits not verifiable from repo; edge fns unthrottled |
| Error leakage | OK-ish | Client surfaces Supabase error messages to users (acceptable for MVP); edge fns return raw error strings |

## 11. Build and Lint Results

Executed 2026-12-21 in `client/` (Node/npm as-is; no code changed to make them pass):

| Check | Result |
|---|---|
| `npm run build` | ✅ **Passed** in 0.48 s — `dist/index.html` 0.46 kB, CSS 144 kB (gzip 22 kB), **JS 1,420 kB single chunk** (gzip 374 kB) with ">500 kB" warning (B-06) |
| `npm run lint` (`oxlint`) | ✅ **Passed (exit 0) with 59 warnings, 0 errors** — `set-state-in-effect` (majority), `purity` (`Date` in render), `incompatible-library` (react-hook-form), 9 unused-variable warnings (B-11) |
| Automated tests | ❌ **None exist** — no test files, no `test` script; `npm test` would fail (not run — nothing to run) |
| CI workflow | Present (`.github/workflows/ci.yml`: `npm ci` + lint + build on push/PR). Whether it is currently green on GitHub was **not** verified from this environment |
| Type checking | N/A — plain JSX, no TypeScript/`tsc` step |
| `supabase migration list` | ✅ **Executed 2026-12-21 — migration deployment Verified:** all 30 local migrations match remote; no pending local migrations; no remote-only migrations; `20261013000001`–`20261017000001` confirmed deployed. (`db push --dry-run` not run — nothing was pending to push) |

## 12. Manual Testing Requirements

Nothing below was executed in this audit. Minimum pass before calling the portal "verified":

1. **Auth:** register each of the 4 roles; confirm email verification lands on `/login?verified=true`;
   crafted `auth.signUp` with `{"role":"ADMIN"}` yields a STUDENT row (A-01 regression);
   forgot/reset password round-trip; logout clears session.
2. **Suspended user:** admin suspends a student → that student (fresh login + direct API call) is blocked (expected to **fail today**, B-01).
3. **Core flow (2 accounts):** student completes profile to ≥70% → recruiter creates company/job →
   admin approves → student applies → duplicate apply blocked → recruiter shortlists → schedules
   interview → student receives in-app notification **and email** (expected email to **fail today**, B-02).
4. **CV:** student uploads PDF, rejects >5 MB/non-PDF; recruiter + faculty open signed URL; alumni path likewise.
5. **Alumni:** post job → admin approve → alumni applies to a job → alumni refers a student → student notified.
6. **Faculty:** verify a student, recommend for a published job, create event, view registrations.
7. **Admin:** approve user/company/job, campus approve, reports/charts render (placement stats expected empty, B-04).
8. **Messaging/notifications:** two-account message exchange, unread badges clear on read, delete rules (sender/owner only), realtime without reload.
9. **Reminders:** schedule interview <24 h out → force `cron.job_run('interview-reminders-hourly')` → reminder appears once, second run is a no-op (B-07).
10. **Responsive/accessibility:** 360 px viewport pass over dashboard tables (several pages have no `sm:` classes), keyboard-only navigation, contrast spot-check.
11. **Dashboard ops checks:** Supabase Auth rate limits on; Vercel `VITE_*` set; Resend domain verified; `cron.job_run_details` green; PITR/backup enabled.

## 13. Recommended Next Steps

Ordered by risk removed per effort (all DB changes as **new** migrations; keep the one-task-per-session rule in planning §43):

1. **Close B-01 (High, S–M):** enforce `users.status` in RLS helpers + `ProtectedRoute`; backfill existing PENDING users to ACTIVE deliberately.
2. **Close B-02/B-03 (High, M):** fix email templates/settings/domain; add JWT/service checks to edge functions; revoke `authenticated` EXECUTE on `call_send_email`.
3. ~~**Verify migrations are actually pushed (High, S)**~~ — **Done (Verified 2026-12-21):**
   `supabase migration list` shows all 30 local migrations applied remotely, none pending.
   Remaining hygiene only: record the list in `supabase/migrations/README.md` and re-check after future pushes.
4. **Close B-04 (High, S):** placement-creation trigger on SELECTED.
5. **Run the §12 manual pass (High, S):** especially items 1–4 and 9; write results back into planning §40.
6. **B-05 error states (Medium, S):** apply the AdminApplications pattern to the 6 remaining silent pages.
7. **B-06 code splitting (Medium, S):** lazy routes + recharts chunk.
8. **B-08 profile-error screen (Medium, S)** and **B-10 `.env` untrack (Low, S)**.
9. **Delete or wire dead edge functions (B-09, Low, S)**; remove `DashboardPlaceholder`, `zustand`, stray `console.log`, unused imports; update planning §40/§44 checkboxes and migrations README.
10. **Then features:** saved jobs (PB-02), verify-email resend, public `/companies` + public `/jobs`, CSV export, notification preferences — in that order (planning §42 Phase B).

## 14. Final Project Completion Summary

**Bottom line:** the portal is a coherent, buildable MVP whose core recruitment workflow
(register → profiles → company/job → approval → apply → shortlist → interview) exists end-to-end
in code with unusually thorough RLS/trigger backing. The Oct-2026 Critical (signup escalation)
and three Highs (indexes, bucket, CI) have been fixed **in the repo** since that audit. What
remains red is concentrated, not diffuse: account-status enforcement does nothing, transactional
email cannot reach real users, and placement records are never created — plus everything still
needs its first live, two-account manual pass.

### Feature-status table

Verification key: **Static** = full code path traced in repo + build/lint pass · **Live** = needs §12.

| Feature | Planned | Implementation Status | Verification Status | Related Files | Priority |
|---|---|---|---|---|---|
| Registration (4 roles) | Yes (§2–3) | COMPLETED | Static; migrations deployed Verified (`20261013000001`); live signup behavior unverified | `RegisterPage.jsx`, `AuthProvider.jsx`, migration `20261013000001` | Critical |
| Login / logout / session | Yes | COMPLETED | Static | `LoginPage.jsx`, `AuthProvider.jsx`, `DashboardLayout.jsx` | Critical |
| Password reset | Yes (§3) | IMPLEMENTED BUT NOT VERIFIED | Redirect allowlist/dashboard unverified | `ForgotPasswordPage.jsx`, `ResetPasswordPage.jsx` | High |
| Verify-email resend | Implicit (§25) | NOT IMPLEMENTED | Code absent (static page) | `VerifyEmailPage.jsx` | Medium |
| Frontend RBAC route guards | Yes (§24) | COMPLETED | Static (code inspected) | `ProtectedRoute.jsx`, `App.jsx` | Critical |
| Backend RLS authorization | Yes (§24) | COMPLETED | Static; migrations deployed Verified; live policy behavior unverified | migrations `…00002`+ | Critical |
| Admin approve/suspend users | Yes (§2, §33) | BROKEN / BUG | Static trace: status never enforced (B-01) | `AdminUsersPage.jsx`, `ProtectedRoute.jsx`, `get_user_role()` | High |
| Student profile + sub-sections | Yes (§7) | COMPLETED | Static | `StudentProfilePage.jsx`, `useProfiles.js` | High |
| Alumni profile | Yes (§7, §15) | COMPLETED | Static | `AlumniProfilePage.jsx`, migration `…00017` | High |
| Recruiter + company profile | Yes (§11) | COMPLETED | Static | `CompanyProfilePage.jsx` | High |
| Faculty own profile | Yes (§12) | COMPLETED | Static | `FacultyProfilePage.jsx`, `App.jsx` route | Medium |
| CV upload/update/download | Yes (§7.2) | IMPLEMENTED BUT NOT VERIFIED | Migrations deployed Verified; live upload/signed-URL download unverified | `StudentProfilePage.jsx:1251`, `utils/cv.js`, migrations `…0003/20261015` | High |
| Profile photo upload | Yes (§7.1) | NOT IMPLEMENTED | Column unused in UI | `StudentProfilePage.jsx` | Medium |
| Profile completeness + 70% gate | Yes (§7.3) | COMPLETED | Static (DB trigger = UI checklist) | `StudentDashboardPage.jsx`, migration `20261012` | High |
| Student dashboard | Yes (§35) | COMPLETED | Static | `StudentDashboardPage.jsx` | Medium |
| Alumni dashboard + applications | Yes (§26) | COMPLETED | Static | `AlumniDashboardPage.jsx`, `AlumniApplicationsPage.jsx` | Medium |
| Recruiter dashboard | Yes (§11) | COMPLETED | Static | `RecruiterDashboardPage.jsx`, `DashboardLists.jsx` | Medium |
| Faculty dashboard | Yes (§12) | COMPLETED | Static | `FacultyDashboardPage.jsx` | Medium |
| Admin dashboard | Yes (§18) | COMPLETED | Static | `AdminDashboardPage.jsx` | Medium |
| Job posting/edit/close (recruiter) | Yes (§11) | COMPLETED | Static | `JobFormPage.jsx`, `RecruiterJobsPage.jsx` | Critical |
| Alumni job posting | Yes (§6) | COMPLETED | Static | `AlumniJobFormPage.jsx` | High |
| Job approval (admin + DB guard) | Yes (§5) | COMPLETED | Static | `AdminJobsPage.jsx`, `guard_job_status` | Critical |
| Job search/filter | Yes (§8) | PARTIALLY COMPLETED | Static; salary/deadline/remote filters missing | `JobsPage.jsx` | High |
| Job details page | Yes (§9) | COMPLETED | Static | `JobDetailsPage.jsx` | High |
| Public job browsing (guests) | Yes (§26) | NOT IMPLEMENTED | `/jobs` requires STUDENT/ALUMNI | `App.jsx:66-74` | Medium |
| Internship flow | Yes (§3 Phase 1) | PARTIALLY COMPLETED | Type+filter only, no dedicated flow | `labels.js`, `JobsPage.jsx` | Medium |
| Apply (student + alumni) | Yes (§10) | COMPLETED | Static | `JobDetailsPage.jsx` | Critical |
| Application tracking + stage tracker | Yes (§10) | COMPLETED | Static | `ApplicationsPage.jsx` | High |
| Withdraw application | Yes (§10) | COMPLETED | Static | `ApplicationsPage.jsx` | High |
| Applicant management + bulk | Yes (§11) | COMPLETED | Static | `ApplicantsPage.jsx`, `ApplicantDetailPage.jsx` | Critical |
| Shortlist / status updates | Yes (§10) | COMPLETED | Static | `ApplicantsPage.jsx`, DB triggers | Critical |
| Interview scheduling | Yes (§11) | COMPLETED | Static | `InterviewModal.jsx`, `BulkInterviewModal.jsx` | High |
| Interview reminders (cron) | Yes (§17) | IMPLEMENTED BUT NOT VERIFIED | Dashboard cron run unverified (B-07) | `interview-reminders/index.ts`, `cron-setup*.sql` | Medium |
| Interview feedback / offers | §34-adjacent | NOT IMPLEMENTED | Notes only; no offer step | `InterviewModal.jsx` | Medium |
| Faculty verification | Yes (§12) | PARTIALLY COMPLETED | Flag works; `status` unenforced (B-01) | `FacultyStudentReviewPage.jsx` | High |
| Faculty recommendation | Yes (§12) | COMPLETED | Static | `FacultyStudentReviewPage.jsx`, migration `…00015` | High |
| Faculty skills endorsement | §12-adjacent | NOT IMPLEMENTED | No per-skill UI/table | — | Low |
| Career events (student register/cancel) | Yes (§14) | COMPLETED | Static | `EventsPage.jsx` | Medium |
| Event check-in (ATTENDED) | §14 | NOT IMPLEMENTED | Status label only | `FacultyEventsPage.jsx` | Low |
| Alumni event registration | §14–15 | PARTIALLY COMPLETED | View-only for alumni | `AlumniDashboardPage.jsx:215` | Medium |
| Campus recruitment request + approval | Yes (§13) | PARTIALLY COMPLETED | Eligibility stored/displayed, not enforced | `CampusRecruitmentPage.jsx`, `AdminCampusPage.jsx` | Medium |
| Alumni referrals | Yes (§15) | COMPLETED | Static | `AlumniReferralsPage.jsx` | High |
| Mentorship / networking | §15 | NOT IMPLEMENTED | Mentioned in copy only | `HomePage.jsx` | Low |
| Admin companies/users/jobs mgmt | Yes (§18) | COMPLETED | Static (users action see B-01 row) | `AdminCompaniesPage.jsx` etc. | High |
| Admin monitoring lists error states | §32 | PARTIALLY COMPLETED | 2 of 8 pages fixed (B-05) | `AdminJobsPage.jsx:25` … | Medium |
| Analytics + reports (charts) | Yes (§18) | PARTIALLY COMPLETED | Placement data empty (B-04); no export | `AdminAnalyticsPage.jsx`, `AdminReportsPage.jsx`, `FacultyReportsPage.jsx` | Medium |
| Placement records creation | Yes (§5) | NOT IMPLEMENTED | Zero inserts anywhere (B-04) | migrations, `ApplicantDetailPage.jsx` | High |
| Reports CSV/PDF export | §18-adjacent | NOT IMPLEMENTED | No export code | `AdminReportsPage.jsx` | Medium |
| Job reporting (spam) | Yes (§3) | COMPLETED | Static | `JobDetailsPage.jsx`, `AdminReportsPage.jsx` | Medium |
| In-app notifications | Yes (§17) | COMPLETED | Static; realtime live-unverified | `NotificationsPage.jsx`, `DashboardLayout.jsx`, migration `…00014` | High |
| Email notifications | Yes (§17) | BROKEN / BUG | Template mismatch + Resend test domain (B-02) | `send-email/index.ts`, migration `…00015`, `utils/email.js` | High |
| Messaging (1-to-1) | Yes (§16) | IMPLEMENTED BUT NOT VERIFIED | Realtime needs live 2-account test | `MessagesPage.jsx`, `MessageThreadPage.jsx`, `useMessages.js` | Medium |
| Notification preferences | §17-adjacent | NOT IMPLEMENTED | No prefs column/UI | — | Medium |
| Saved jobs / job alerts | Phase-2-adjacent | NOT IMPLEMENTED | No table/UI | — | High |
| Public company pages | §26 | NOT IMPLEMENTED | No `/companies` route | `App.jsx` | Medium |
| About / contact / FAQ / legal | §26 | NOT IMPLEMENTED | No routes/pages | `App.jsx` | Low |
| Announcements / noticeboard | — | NOT IMPLEMENTED | No code | — | Medium |
| Bulk student import | — | NOT IMPLEMENTED | No code | — | Medium |
| Certificates / CV builder + PDF | §7.2-adjacent | NOT IMPLEMENTED | Upload-only CVs | — | Medium |
| Skill match display | §34 (basic) | PARTIALLY COMPLETED | % overlap only; no AI/CV parsing | `utils/matching.js`, `JobCard.jsx:13` | Low |
| AI features (Phase 3) | §34 | NOT IMPLEMENTED | By-design post-MVP | — | Low |
| Dark-mode toggle | — | PARTIALLY COMPLETED | Theme configured, no switch | `index.css:3` | Low |
| Responsive UI | Yes (§31) | IMPLEMENTED BUT NOT VERIFIED | Needs browser pass (§12.10) | `DashboardLayout.jsx`, pages | Medium |
| Automated tests | Yes (§31) | NOT IMPLEMENTED | Zero test files/scripts | `client/package.json` | High |
| CI (lint + build) | §31-adjacent | COMPLETED | Workflow present; GitHub run unverified | `.github/workflows/ci.yml` | Medium |
| Code splitting / bundle perf | — | NOT IMPLEMENTED | 1.42 MB single chunk (B-06) | `vite.config.js`, `App.jsx` | Medium |
| Audit-log admin actions | §32 | PARTIALLY COMPLETED | Table exists; live actions not logged | `audit_logs`, dead `process-approval` | Medium |
| Rate limiting | §32 | PARTIALLY COMPLETED | Docs/dashboard only (B-03 edge) | `docs/RATE_LIMITS.md` | Medium |

### Counts

| Category | Count |
|---|---|
| COMPLETED | 31 |
| PARTIALLY COMPLETED | 11 |
| NOT IMPLEMENTED | 19 |
| IMPLEMENTED BUT NOT VERIFIED | 5 |
| BROKEN / BUG | 2 |
| **Total features audited** | **68** |

Plus 12 tracked issues (B-01…B-12): 4 High (B-01…B-04), 5 Medium (B-05…B-09), 3 Low
(B-10…B-12) — see §8/§13 for the ordered fix list. No feature above is marked COMPLETED on documentation
claims alone; every COMPLETED row was traced in code and the client builds/lints clean today.
**Migration deployment is no longer an unknown:** `supabase migration list` (2026-12-21) verifies
all 30 local migrations — including `20261013`–`20261017` — are applied to the live project with
nothing pending. What remains unverified is runtime *behavior* (exploit regression test, realtime,
email delivery, cron runs); run the §12 manual pass before trusting those paths in production.
