# Chapter 5: Implementation

## 5.1 Development environment

**Table 5.1: Development environment (from `client/package.json`)**

| Component | Choice |
| --- | --- |
| Client | React 19.2.8, Vite 8.2.2, React Router 7.18.3, React Hook Form 7.87 |
| Styling | Tailwind CSS 4.3.3, DaisyUI 5.7.22, Lucide icons |
| Charts | Recharts 3.10.1 (lazy chunks for reports/analytics) |
| Backend client | `@supabase/supabase-js` 2.112.4 |
| Database | PostgreSQL 17 on Supabase cloud; 34 versioned migrations |
| Edge functions | Deno functions `send-email`, `interview-reminders` |
| Email | Resend (test-domain sender until a domain is verified) |
| Hosting / CI | Vercel (SPA rewrite); GitHub Actions lint+build, Node 22 |

The code comprises 45 page components, 11 components, 3 hooks, and
approximately 16,600 lines of client source; the migration history is about
3,900 lines of SQL across 34 files.

## 5.2 Folder structure

```text
client/src/
  App.jsx            routes + lazy loading + ProtectedRoute guards
  context/           AuthProvider (session, profile, sign in/up/reset)
  hooks/             useAuth, useProfiles (data + notifications realtime),
                     useMessages (conversations realtime)
  lib/supabase.js    Supabase client from VITE_* env vars
  utils/             roles, labels, completeness, matching, cv, email, format
  components/        layout, auth, interviews, jobs, recruiter, admin, ui
  pages/             public, auth, student, alumni, recruiter, faculty, admin
supabase/
  migrations/        34 numbered SQL migrations (schema, RLS, fixes)
  functions/         send-email/, interview-reminders/
  cron-setup*.sql    hourly pg_cron reminder schedule
```

## 5.3 Module implementation

**Authentication and authorisation.** `AuthProvider` wraps Supabase Auth
(sign-in, sign-up, password reset/update) and loads the `public.users` row;
a profile-error screen and an account-status screen handle failure and
PENDING/SUSPENDED states. `ProtectedRoute` enforces role access per route in
`App.jsx`. Registration offers only STUDENT, ALUMNI, RECRUITER, and FACULTY
([1]); the database allowlist is the real control (Excerpt 5.1, in part the
client mirror).

```js
// Roles selectable at self-registration. Admin is granted by the institution only.
export const REGISTERABLE_ROLES = [ROLES.STUDENT, ROLES.ALUMNI, ROLES.RECRUITER, ROLES.FACULTY]
```

**File: `client/src/utils/roles.js` (lines 17–18)**

**Student and alumni modules.** Student profile sections (education, skills,
experience, projects, CV upload via signed URLs) live in a large page component
with a completeness checklist computed by `utils/completeness.js` (9 student
items, 8 alumni items, threshold constant 70). Alumni reuse the recruiter
applicant components for their own posts and have parity profile sub-tables.
Skill matching on job cards is a simple deterministic percentage
(`utils/matching.js`), not a learned model [1].

**Jobs and applications.** `JobsPage` searches/filters published jobs;
`JobDetailsPage` applies with a CV choice, a fresh completeness re-check, and
friendly handling of duplicate (23505) and below-70% trigger errors
(Excerpt 5.2). The database trigger remains authoritative (Excerpt 5.3).

```js
const { error: err } = await supabase.from('applications').insert(payload)
if (err) {
  if (err.code === '23505') {
    setApplyError('You have already applied to this job.')
  } else if (/70% complete/i.test(err.message ?? '')) {
    setApplyError('Your profile must be at least 70% complete before you can apply.')
```

**File: `client/src/pages/jobs/JobDetailsPage.jsx` (lines 135–141)**

```sql
v_score := public.profile_completeness(v_user_id);
if v_score < 70 then raise exception 'Profile must be at least 70%% complete to apply.';
end if;
```

**File: `supabase/migrations/20261012000001_application_completeness_guard.sql` (lines 188–190)**

**Recruiter module.** Company profile with read-only verification badges,
job CRUD with submit-for-approval, applicant lists with filters and bulk
status updates (`Promise.allSettled`), applicant detail with CV review, and
single/bulk interview modals. Campus requests insert into
`campus_recruitment` with an eligibility payload.

**Faculty module.** Student list and full-profile review with verify/unverify
and recommend actions, event management, and placement reports.

**Admin module.** Ten pages: dashboard counts and queues, users (approve/
suspend/verify/message), jobs (approval transitions), companies (verify/
reject), read-only application/interview monitoring with error+retry states,
events CRUD, reports and analytics (Recharts), and campus approvals.

**Messaging, notifications, and email.** Threads are created through the
`start_conversation` RPC; `useMessages` and the notifications hook subscribe
to Realtime changes and clean up channels on unmount. Unread badges derive
from `my_conversations`/`last_read_at` and notification `is_read` flags.
Email is trigger-driven only, as designed in Section 4.7 [9].

**Placement and account-status enforcement.** Two late migrations complete
the core loops: placements are synchronised from application status
(Excerpt 5.4), and role helpers return a role only for ACTIVE accounts
(Excerpt 5.5). The Supabase client itself is configured purely from
environment variables (Excerpt 5.6).

```sql
if new.status = 'SELECTED' then
  insert into public.placements (
    application_id, student_id, applicant_user_id, job_id, company_id, offer_date
  ) values (
    new.id, new.student_id, new.applicant_user_id, new.job_id,
    (select company_id from public.jobs where id = new.job_id), current_date
  ) on conflict (application_id) where application_id is not null do nothing;
```

**File: `supabase/migrations/20261223000001_placement_on_selected.sql` (lines 64–75, condensed)**

```sql
select case
  when public.current_account_status() = 'ACTIVE'::public.user_status
  then role
end
from public.users where id = auth.uid()
```

**File: `supabase/migrations/20261221000001_enforce_account_status.sql` (lines 55–60)**

```js
const supabaseUrl = import.meta.env.VITE_SUPABASE_URL
const supabaseAnonKey = import.meta.env.VITE_SUPABASE_ANON_KEY
export const supabase = createClient(supabaseUrl || 'http://localhost:54321', supabaseAnonKey || '')
```

**File: `client/src/lib/supabase.js` (lines 3–11, condensed)**

## 5.4 Deployment pipeline

Pushing to the repository triggers GitHub Actions: Node 22, `npm ci`,
`npm run lint`, `npm run build` [11]. Vercel serves the built SPA with a
rewrite of all paths to `index.html` so client-side routes work on refresh
[10]. Supabase holds the database, Auth, Storage, Realtime, and Edge
Functions; schema changes are applied as new numbered migrations, never by
editing applied migrations. Operator steps that cannot be committed are
documented instead: pasting the service-role key into the cron SQL at run
time only, verifying a Resend domain, and setting function secrets
(`RESEND_API_KEY`, `EMAIL_FROM`, `CRON_SECRET`).

## 5.5 Challenges and solutions (from project history)

1. **Signup privilege escalation (audit A-01, Critical).** The original
   trigger cast client metadata directly to the role enum, allowing
   self-registration as ADMIN. Solution: CASE allowlist migration; ADMIN can
   now be created only manually by an existing administrator.
2. **Users could change their own role/status.** Own-row RLS had no column
   limits. Solution: `guard_users_privileged_columns` trigger.
3. **PENDING/SUSPENDED accounts retained API access.** Solution: ACTIVE-only
   helpers and policy predicates (B-01), preserving the account-status screen.
4. **Missing FK indexes and unversioned storage bucket (A-02/A-03).**
   Solutions: index migration and an idempotent bucket-seed migration.
5. **Silent admin list failures and blocking `alert()` calls.** Solutions:
   error+retry UI on monitoring pages; inline flash feedback.
6. **Placements table never written.** Solution: `sync_placement_on_status`
   trigger with backfill (B-04).
7. **Large single bundle (1.29 MB at audit).** Solution: route-level
   `React.lazy` splitting; the December build emits many small route chunks
   (Chapter 6).
8. **Email invocation from the browser.** Solution: triggers call the
   function with the service-role key; the client stub sends nothing (B-03).
