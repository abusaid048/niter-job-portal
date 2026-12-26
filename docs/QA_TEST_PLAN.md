# NITER Job Portal — Manual QA Test Plan

**Basis:** `docs/PROJECT_STATUS_AUDIT.md` §12, updated for fixes applied after that audit
(B-01 account-status enforcement, B-02/B-03 email & Edge Function authorization,
B-04 placement-on-SELECTED). Where §12's expectations are now outdated, this plan reflects
current intended behavior (e.g. suspended users *should* now be blocked).

**Status:** NOT EXECUTED. Every `Actual result` / `Result` field is intentionally blank.
Nothing is marked PASS without execution evidence (screenshot, SQL output, or log excerpt
recorded in the Actual field).

**Legend:** `[2-ACCT]` = requires two separate accounts/sessions ·
`[DASH]` = requires Supabase Dashboard (or Vercel/Resend) access ·
`[BLOCKED: …]` = cannot pass until the named operator step is done.

---

## 1. How to use

1. Provision accounts per §2. Record build/commit + date + tester in §6 log.
2. Execute in ID order. For each test: fill **Actual result** with observed behavior (+ evidence),
   tick **PASS** only if Actual exactly matches Expected, else **FAIL** and file a defect
   (template in §5) referencing the audit issue ID where applicable (B-01…B-12).
3. `[BLOCKED]` tests: record blocker in Actual, leave Result unticked, do not mark FAIL against
   the application — track as environment defects instead.

## 2. Test environment & accounts

**Environment:** production Vercel URL `<APP_URL>` against the linked Supabase project
`jbykthdducpsyirztatq` (same setup as recent fixes). Browsers: latest Chrome + one mobile
viewport pass (§18). DevTools console open during all tests; note any red errors in Actual.

| Account | Role | Status needed | Provisioning |
|---|---|---|---|
| `qa.admin@…` | ADMIN | ACTIVE | Use existing live admin (only one exists — see TC-STAT-09) |
| `qa.student@…` | STUDENT | ACTIVE (after TC-STAT-06 approval) | Register fresh (§3) |
| `qa.alumni@…` | ALUMNI | ACTIVE | Register fresh |
| `qa.recruiter@…` | RECRUITER | ACTIVE | Register fresh |
| `qa.faculty@…` | FACULTY | ACTIVE | Register fresh |
| `qa.pending@…` | STUDENT | PENDING (do not approve until §6) | Register fresh, leave unapproved |
| `qa.suspended@…` | STUDENT | SUSPENDED | Register fresh → approve → admin suspends (TC-STAT-04 setup) |
| `qa.admin2@…` | ADMIN | ACTIVE | `[DASH]` create via SQL only if TC-STAT-09 is run |

Email inbox access is required for §5 (verification/reset) — use real inboxes the tester controls,
not disposable addresses, because confirmation/restricted-domain behavior is under test.

**Known blockers before execution:** email-delivery tests (§15) need a verified Resend domain +
`EMAIL_FROM` secret + Vault `service_role_key`; cron positive-path tests (§16) need
`CRON_SECRET` set. See audit `docs/EMAIL_DEPLOY_CHECKLIST.md`.

---

## 3. Test cases

### Area 1 — Registration and login (all four allowed roles)

#### TC-AUTH-01 · Register as Student `[2-ACCT]`
- **Preconditions:** logged out; unused email `qa.student@…`.
- **Steps:** 1. Open `<APP_URL>/register`. 2. Enter name/email/password (≥8 chars)/confirm; Role = Student. 3. Submit.
- **Expected:** confirmation-email flow starts; after verifying, account exists with role STUDENT, status PENDING; lands on `/login?verified=true`.
- **Actual result:** 
- **Result:** ☐ PASS ☐ FAIL

#### TC-AUTH-02 · Register as Alumni `[2-ACCT]`
- **Preconditions:** logged out; unused email. **Steps:** as TC-AUTH-01 with Role = Alumni.
- **Expected:** role ALUMNI, status PENDING after verification.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-AUTH-03 · Register as Recruiter `[2-ACCT]`
- **Preconditions/Steps:** as TC-AUTH-01 with Role = Recruiter. **Expected:** role RECRUITER, status PENDING.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-AUTH-04 · Register as Faculty `[2-ACCT]`
- **Preconditions/Steps:** as TC-AUTH-01 with Role = Faculty. **Expected:** role FACULTY, status PENDING.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-AUTH-05 · Login redirects per role
- **Preconditions:** admin has approved all four accounts from TC-AUTH-01…04 (TC-STAT-06). Logged out.
- **Steps:** sign in as each role in turn; observe landing page; sign out.
- **Expected:** STUDENT→`/student/dashboard`, ALUMNI→`/alumni/dashboard`, RECRUITER→`/recruiter/dashboard`, FACULTY→`/faculty/dashboard`, ADMIN→`/admin/dashboard`.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-AUTH-06 · Weak / mismatched registration data rejected
- **Preconditions:** logged out. **Steps:** (a) password <8 chars; (b) mismatched confirm; (c) malformed email — submit each.
- **Expected:** inline validation errors; no account created in any case.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-AUTH-07 · Logout clears session
- **Preconditions:** signed in as student. **Steps:** sign out; press browser Back; open `/student/dashboard` directly.
- **Expected:** redirected to `/login`; no authenticated data visible.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-AUTH-08 · Wrong password rejected
- **Preconditions:** known account. **Steps:** login with incorrect password ×3.
- **Expected:** error shown, no session; (note any rate-limit message after repeated attempts — record actual).
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

### Area 2 — Signup role-escalation regression (A-01/B-03 family)

#### TC-ESC-01 · ADMIN not offered in UI
- **Preconditions:** logged out. **Steps:** open `/register`, inspect Role dropdown.
- **Expected:** only Student/Alumni/Recruiter/Faculty selectable; no ADMIN option.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-ESC-02 · Crafted ADMIN signup via API `[DASH]` (verify row)
- **Preconditions:** Supabase URL + anon key from `client/.env.example` values in use; SQL access to confirm.
- **Steps:** 1. `POST {SUPABASE_URL}/auth/v1/signup` with `{"email":"qa.escalation@…","password":"…","data":{"name":"QA Esc","role":"ADMIN"}}` and apikey header = anon key. 2. Confirm email if required. 3. `[DASH]` SQL: `select role, status from public.users where email='qa.escalation@…';` 4. Sign in via UI.
- **Expected:** stored role is **STUDENT** (allowlist default), status PENDING, portal shows pending screen — never admin dashboard.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-ESC-03 · Crafted unknown-role signup via API `[DASH]`
- **Preconditions/Steps:** as TC-ESC-02 with `"role":"SUPERUSER"`.
- **Expected:** stored role is STUDENT.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-ESC-04 · Self-escalation via profile update blocked `[DASH]`
- **Preconditions:** signed-in ACTIVE student session token (DevTools → Network → Authorization header). `[2-ACCT]` not needed.
- **Steps:** via API/curl: `PATCH /rest/v1/users?id=eq.<own-id>` with `{"role":"ADMIN"}`; repeat with `{"status":"ACTIVE"}` as a PENDING user.
- **Expected:** both rejected by `guard_users_privileged_columns` trigger; row unchanged in Dashboard.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

### Area 3 — Password reset and email verification

#### TC-PWD-01 · Forgot-password email arrives `[BLOCKED: SMTP/Resend sender config]`
- **Preconditions:** registered account with accessible inbox. **Steps:** `/forgot-password` → submit account email.
- **Expected:** reset email received within ~2 min; link points to `<APP_URL>/reset-password`.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-PWD-02 · Reset round-trip `[BLOCKED: TC-PWD-01]`
- **Steps:** open emailed link → set new password (≥8) → submit → go to `/login` → sign in with new password; then try old password.
- **Expected:** new password works, old password rejected.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-PWD-03 · Email verification lands correctly
- **Preconditions:** fresh registration (TC-AUTH-01 flow). **Steps:** click confirmation link in email.
- **Expected:** lands on `/login?verified=true` with “Email verified!” banner; sign-in then works (subject to status gate §6).
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-PWD-04 · Verification resend (known gap — expect FAIL)
- **Preconditions:** account registered but email not verified. **Steps:** open `/verify-email`; look for a resend action; wait and request again if present.
- **Expected (correct behavior):** a working “Resend email” action exists. **Known current state:** page is static — record FAIL with screenshot unless fixed.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

### Area 4 — ACTIVE / PENDING / SUSPENDED access (B-01)

#### TC-STAT-01 · PENDING user sees pending screen, no portal access
- **Preconditions:** `qa.pending@…` registered + verified, NOT approved. **Steps:** sign in; try direct URLs `/student/dashboard`, `/jobs`, `/messages`.
- **Expected:** every attempt lands on `/account-status` (pending variant); Sign out works.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-STAT-02 · SUSPENDED user blocked in UI `[2-ACCT]`
- **Preconditions:** `qa.suspended@…` ACTIVE and signed in on Browser/profile B. `[2-ACCT]` admin in profile A.
- **Steps:** 1. Admin: Admin → Users → Suspend `qa.suspended`. 2. In profile B: navigate/refresh, then direct-URL `/student/dashboard`.
- **Expected:** suspended screen shown; no portal data rendered.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-STAT-03 · SUSPENDED user blocked at API level `[DASH]` (token capture)
- **Preconditions:** suspended account's access token (DevTools). **Steps:** `GET /rest/v1/students?select=*`, `GET /rest/v1/applications?select=*`, `GET /rest/v1/notifications?select=*` with that token.
- **Expected:** empty results / denied — RLS returns no own rows (role helpers return null for non-ACTIVE).
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-STAT-04 · Admin approval activates PENDING user `[2-ACCT]`
- **Preconditions:** `qa.pending@…` on pending screen. **Steps:** Admin → Users → Approve; user refreshes.
- **Expected:** user reaches their role dashboard without re-login.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-STAT-05 · Reactivation restores access `[2-ACCT]`
- **Preconditions:** suspended user from TC-STAT-02. **Steps:** Admin → Users → Activate; user refreshes/signs in.
- **Expected:** normal role access restored.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-STAT-06 · Admin approval of the four §1 accounts (setup gate)
- **Preconditions:** TC-AUTH-01…04 accounts exist (PENDING). **Steps:** Admin → Users → Approve each.
- **Expected:** all four become ACTIVE; TC-AUTH-05 can proceed. (This is also the justified-condition proof for *not* bulk-approving: approval is per-account here.)
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-STAT-07 · Admin cannot suspend own account `[2-ACCT]` not required
- **Preconditions:** signed in as admin (only live admin). **Steps:** Admin → Users → locate own row; attempt suspend via UI; repeat via API `PATCH users` status=SUSPENDED with admin token.
- **Expected:** UI button disabled; API rejected by `guard_admin_suspension` trigger.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-STAT-08 · Last-active-admin protection `[DASH]`
- **Preconditions:** second ACTIVE admin exists (`qa.admin2@…`, created via SQL `[DASH]`) OR test skipped with recorded reason. **Steps:** suspend admin2 (OK); attempt suspending the remaining admin via API.
- **Expected:** second suspension rejected (“last active admin”).
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-STAT-09 · Suspended user messaging RPC denied `[2-ACCT]`
- **Preconditions:** suspended student's token. **Steps:** via API: `POST /rest/v1/rpc/start_conversation` `{"p_other_user":"<recruiter id>"}`.
- **Expected:** error `Account is not active`; no conversation created (check recruiter's Messages).
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

### Area 5 — Student profile completeness and 70% application restriction

#### TC-PROF-01 · Completeness checklist math (student, 9 items)
- **Preconditions:** ACTIVE student, empty profile. **Steps:** open Student Dashboard + Profile; fill items one at a time (student ID+dept, session, phone, bio/link, education, skill, experience, project, CV); record % after each.
- **Expected:** % increments = round(done/9·100); checklist ticks match DB contents; dashboard card and profile page agree.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-PROF-02 · Apply below 70% blocked in UI `[2-ACCT]`
- **Preconditions:** student <70% (e.g. 4/9); recruiter job PUBLISHED. **Steps:** Jobs → job → Apply.
- **Expected:** friendly “profile must be at least 70% complete” error + prompt to complete profile; no application row created.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-PROF-03 · Direct API insert below 70% blocked by DB `[DASH]` (verify)
- **Preconditions:** <70% student token. **Steps:** `POST /rest/v1/applications` with `{"job_id":…,"student_id":<own>}`; `[DASH]` confirm no row.
- **Expected:** rejected with `Profile must be at least 70% complete to apply.` (trigger `trg_applications_guard_completeness`), not merely a UI block.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-PROF-04 · Apply at/above 70% succeeds `[2-ACCT]` (setup for §9–11)
- **Preconditions:** student ≥7/9 items (78%). **Steps:** apply with CV selected + cover letter.
- **Expected:** success; application appears in student Applications as APPLIED; recruiter sees it (TC-APP-01).
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-PROF-05 · Alumni completeness gate (8 items)
- **Preconditions:** ACTIVE alumni <70% learns the gate; then complete ≥6/8 (75%). **Steps:** attempt apply below, complete profile, apply again.
- **Expected:** blocked below (UI + same message), allowed at ≥70%.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-PROF-06 · Profile CRUD + delete confirmations
- **Preconditions:** ACTIVE student. **Steps:** add/edit/delete one education, skill, experience, project; cancel a delete dialog once.
- **Expected:** changes persist after reload; cancel leaves data intact; success feedback shown inline (no blocking `alert()`).
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

### Area 6 — CV upload, validation, signed-URL access

#### TC-CV-01 · Valid PDF upload `[2-ACCT]` (student setup)
- **Preconditions:** ACTIVE student. **Steps:** Profile → CV → upload a valid `.pdf` <5 MB.
- **Expected:** upload succeeds; CV listed; completeness CV item ticks.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-CV-02 · Oversize / wrong-type uploads rejected
- **Preconditions:** ACTIVE student. **Steps:** attempt (a) >5 MB PDF, (b) `.exe`/`.png` renamed file, (c) valid `.docx`.
- **Expected:** (a)(b) rejected with clear message, nothing stored; (c) accepted. Record exact messages.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-CV-03 · Student downloads own CV
- **Preconditions:** TC-CV-01 done. **Steps:** click CV download/view.
- **Expected:** signed URL (~60 s) opens the file.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-CV-04 · Recruiter opens applicant CV `[2-ACCT]`
- **Preconditions:** student applied to recruiter's job with that CV (TC-PROF-04). **Steps:** recruiter → Applicants → applicant → open CV.
- **Expected:** file opens; unrelated applicant CVs also accessible only via their applications.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-CV-05 · Faculty opens student CV `[2-ACCT]`
- **Preconditions:** student exists with CV. **Steps:** faculty → Students → student → open CV.
- **Expected:** file opens for ACTIVE faculty.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-CV-06 · Alumni CV path `[2-ACCT]`
- **Preconditions:** ACTIVE alumni uploads CV (Alumni Profile), applies to a job. **Steps:** job poster (recruiter/admin) opens alumni applicant CV.
- **Expected:** upload + poster read both work on the alumni tables/storage paths.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-CV-07 · Cross-student CV access denied `[2-ACCT]`
- **Preconditions:** second ACTIVE student B. **Steps:** B attempts applicant-CV storage read via API for student A's file path (from a signed URL captured in TC-CV-03, after expiry or fresh).
- **Expected:** denied/empty — no access to another student's CV outside an application relationship.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

### Area 7 — Recruiter company and job creation

#### TC-REC-01 · Create/edit company profile `[2-ACCT]` setup
- **Preconditions:** ACTIVE recruiter with no company linked (or fresh recruiter account). **Steps:** Recruiter → Company; complete profile; save.
- **Expected:** company saved as unverified/pending; verification badge read-only; if unlinked-state messaging appears instead, record exact copy (dead-end check).
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-REC-02 · Admin verifies company `[2-ACCT]`
- **Preconditions:** TC-REC-01 company pending. **Steps:** Admin → Companies → Verify.
- **Expected:** status VERIFIED; recruiter sees verified badge; job creation against company now possible end-to-end.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-REC-03 · Create job (draft) `[2-ACCT]`
- **Preconditions:** verified company. **Steps:** Recruiter → Jobs → New; fill all required fields incl. skills/department/type; save.
- **Expected:** job saved as DRAFT; visible only to recruiter; NOT in student job search.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-REC-04 · Edit draft + submit for approval
- **Preconditions:** TC-REC-03 draft. **Steps:** edit title; Submit for approval.
- **Expected:** status PENDING_APPROVAL; student search still excludes it.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-REC-05 · Close / reopen / edit closed job
- **Preconditions:** a PUBLISHED job (after §8). **Steps:** Close it → confirm gone from student search → Edit → Reopen/resubmit per UI.
- **Expected:** each transition reflected for students; recruiter can delete own CLOSED job (TC-REC-06).
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-REC-06 · Delete own closed job only
- **Preconditions:** CLOSED job owned by recruiter A. **Steps:** delete as A; as recruiter B attempt delete via API.
- **Expected:** A succeeds; B denied (`jobs: delete own closed` is owner+status-scoped).
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

### Area 8 — Admin job approval

#### TC-ADM-01 · Approve → published & visible `[2-ACCT]`
- **Preconditions:** job PENDING_APPROVAL (TC-REC-04). **Steps:** Admin → Jobs → Approve/Publish; student searches Jobs.
- **Expected:** job PUBLISHED, appears in student/alumni search with company name; recruiter gets job-approved in-app notification.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-ADM-02 · Reject job with feedback path
- **Preconditions:** second pending job. **Steps:** Admin → Jobs → Reject.
- **Expected:** status REJECTED; recruiter sees rejection; students never see it.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-ADM-03 · Recruiter cannot self-publish via API `[DASH]` (verify)
- **Preconditions:** recruiter token; own DRAFT job id. **Steps:** `PATCH /rest/v1/jobs?id=eq.<id>` `{"status":"PUBLISHED"}`.
- **Expected:** rejected — `Only admins can publish jobs` (trigger `guard_job_status`).
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-ADM-04 · Job search/filter correctness `[2-ACCT]`
- **Preconditions:** ≥3 published jobs differing in type/department/experience/location/skills.
- **Steps:** student Jobs page: keyword search (title, company, skill), then each filter singly and combined; clear filters.
- **Expected:** results match filter semantics; empty state message when no match; counts sane.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-ADM-05 · Expired/deadline-passed job not actionable `[2-ACCT]`
- **Preconditions:** published job whose deadline is past (seed via recruiter edit or `[DASH]` update). **Steps:** student opens detail → Apply area.
- **Expected:** apply unavailable/blocked with deadline indication.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

### Area 9 — Student and alumni applications

#### TC-APP-01 · Student application end-to-end `[2-ACCT]`
- **Preconditions:** TC-PROF-04 setup. **Steps:** apply (CV + cover letter) → student Applications list → recruiter Applicants list.
- **Expected:** one application APPLIED on both sides with correct job/company/date; recruiter gets in-app notification.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-APP-02 · Alumni application end-to-end `[2-ACCT]`
- **Preconditions:** ACTIVE alumni ≥70%. **Steps:** alumni applies to a published job; check alumni Applications + that job's applicant list (recruiter/admin view).
- **Expected:** application recorded under alumnus (`applicant_user_id`), pipeline handling identical to student applications.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-APP-03 · Withdraw application `[2-ACCT]`
- **Preconditions:** APPLIED application. **Steps:** student → Applications → Withdraw (confirm dialog).
- **Expected:** status WITHDRAWN; stage tracker shows terminal state; recruiter no longer counts it as active.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-APP-04 · Apply to unpublished job blocked `[DASH]` (API)
- **Preconditions:** DRAFT job id; student token. **Steps:** `POST /rest/v1/applications` for that job (student ≥70%).
- **Expected:** rejected by RLS/policy or DB check — record exact behavior; if it succeeds, FAIL (major).
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

### Area 10 — Duplicate application prevention

#### TC-DUP-01 · Double-submit in UI `[2-ACCT]`
- **Preconditions:** eligible student, published job. **Steps:** double-click Apply / submit twice rapidly.
- **Expected:** exactly one application row; second attempt shows “already applied” (button-disable + handling).
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-DUP-02 · Direct duplicate insert (student) `[DASH]` (verify rows)
- **Preconditions:** existing application. **Steps:** `POST /rest/v1/applications` same job+student; `[DASH]` row count check.
- **Expected:** HTTP 409/`23505`; still exactly one row (unique `uq_applications_student_job`).
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-DUP-03 · Duplicate after withdrawal
- **Preconditions:** withdrawn application (TC-APP-03). **Steps:** apply again to same job.
- **Expected:** record actual behavior (expected: blocked as already-applied unless product intends re-apply); flag as product decision if allowed creates a second row.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

### Area 11 — Shortlisting and interview scheduling

#### TC-PIP-01 · Status pipeline transitions `[2-ACCT]`
- **Preconditions:** APPLIED application. **Steps:** recruiter: APPLIED → UNDER_REVIEW → SHORTLISTED, checking student view after each.
- **Expected:** student status badge + stage tracker update; in-app notification per change (content per §14).
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-PIP-02 · Bulk status update
- **Preconditions:** ≥3 applicants on one job. **Steps:** bulk-select → set UNDER_REVIEW → submit; force one bad row if UI permits.
- **Expected:** valid rows updated; partial-failure feedback accurate (per-row results, no silent success).
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-PIP-03 · Invalid transition blocked
- **Preconditions:** SELECTED application (terminal). **Steps:** attempt moving it back via UI dropdowns.
- **Expected:** not offered or rejected with message (client `VALID_STATUS_TRANSITIONS`); record actual.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-PIP-04 · Schedule interview (single) `[2-ACCT]`
- **Preconditions:** SHORTLISTED applicant. **Steps:** recruiter → Schedule interview: future date/time, venue or meeting link, notes → Save.
- **Expected:** interview created; application → INTERVIEW_SCHEDULED; student Interviews page lists it with details; student notified in-app.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-PIP-05 · Bulk interview scheduling
- **Preconditions:** ≥2 shortlisted. **Steps:** bulk schedule with 30-min gap.
- **Expected:** interviews created without time overlaps per applicant; each student sees own interview only.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-PIP-06 · Applicant filtering
- **Preconditions:** mixed applicants (departments/CGPA/skills/status). **Steps:** recruiter Applicants filters singly/combined.
- **Expected:** lists match filters; empty-state correct.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

### Area 12 — Faculty verification and recommendations

#### TC-FAC-01 · Verify / unverify student `[2-ACCT]`
- **Preconditions:** ACTIVE faculty; student with profile. **Steps:** Faculty → Students → student → Verify; reload as recruiter/student; Unverify.
- **Expected:** `is_verified` badge toggles everywhere it is shown; action rejected for non-faculty role (API spot-check).
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-FAC-02 · Recommend student for a job `[2-ACCT]`
- **Preconditions:** published job; eligible student. **Steps:** faculty student review → Recommend (job + message) → student checks Notifications + dashboard recommendations.
- **Expected:** recommendation recorded; student notified with faculty name/message.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-FAC-03 · Faculty events CRUD + registrations view `[2-ACCT]`
- **Preconditions:** ACTIVE faculty. **Steps:** create event (all fields) → student registers → faculty sees registration; faculty edits/cancels event per UI.
- **Expected:** student sees event, registration counts correct on both sides.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-FAC-04 · Faculty profile page
- **Preconditions:** ACTIVE faculty. **Steps:** Faculty → My Profile → edit department/designation → save → reload.
- **Expected:** persists; /faculty/profile route guarded (student token → bounced).
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-FAC-05 · Placement/employment reports render `[2-ACCT]`
- **Preconditions:** ≥1 placement exists (§17) + ≥1 without. **Steps:** Faculty → Reports; check charts/tables vs SQL counts.
- **Expected:** numbers match `placements` data; empty-placement state handled gracefully before §17 data exists.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

### Area 13 — Alumni referrals

#### TC-ALU-01 · Alumni posts job → approval → published `[2-ACCT]`
- **Preconditions:** ACTIVE alumni (verified account). **Steps:** Alumni → Post a Job → submit; Admin approves; student searches.
- **Expected:** DRAFT→PENDING_APPROVAL→PUBLISHED identical to recruiter flow; alumni dashboard shows status at each step.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-ALU-02 · Alumni refers a student `[2-ACCT]`
- **Preconditions:** published job; target student exists. **Steps:** Alumni → Referrals → select student + message → submit. Student: Notifications + referrals view.
- **Expected:** referral recorded; student notified (“referred by …”); alumni track list shows it.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-ALU-03 · Alumni-as-poster applicant handling `[2-ACCT]`
- **Preconditions:** student applied to alumni-posted job. **Steps:** alumni opens that job's applicants + one applicant detail; attempt CV open.
- **Expected:** pipeline readable/actionable as poster; a different alumnus cannot read those applicants.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-ALU-04 · Alumni event visibility (known partial)
- **Preconditions:** upcoming event exists. **Steps:** alumni dashboard events section.
- **Expected (correct behavior):** alumni can register. **Known current state:** view-only — record FAIL/partial with screenshot.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

### Area 14 — In-app notifications and messaging realtime

#### TC-MSG-01 · Start conversation + first message `[2-ACCT]`
- **Preconditions:** student + recruiter (job poster) ACTIVE. **Steps:** student → Applications → Message recruiter (or Messages → New); send “Hello, I applied…”.
- **Expected:** thread opens; recruiter sees it in Messages with unread indicator.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-MSG-02 · Realtime delivery without reload `[2-ACCT]`
- **Preconditions:** both users on thread page, separate browsers. **Steps:** A sends → B observes; B replies → A observes; repeat reversed. Note latency.
- **Expected:** messages appear live both ways; no duplicates after reload; console has no realtime errors.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-MSG-03 · Unread badges clear on read
- **Preconditions:** unread messages + notifications pending. **Steps:** open thread/notification bell; navigate away/back.
- **Expected:** badges clear and stay cleared after reload.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-MSG-04 · Delete rules (sender-only / owner-only) `[2-ACCT]`
- **Preconditions:** exchange messages/notifications between A and B.
- **Steps:** B tries deleting A's message (UI + API); A deletes own; B deletes own notification; A tries deleting B's notification via API.
- **Expected:** only sender/owner deletions succeed; others denied/absent.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-MSG-05 · Notification center completeness
- **Preconditions:** generate one of each: application submitted (recruiter), status change (student), interview scheduled, referral, recommendation, job approved (poster).
- **Steps:** open bell dropdown + `/notifications`; mark one read; Clear all.
- **Expected:** all generated notifications present with correct titles; clear-all affects only own.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-MSG-06 · Console/network hygiene during realtime
- **Preconditions:** Messages + Notifications pages open. **Steps:** perform TC-MSG-02; inspect console + Network WS frames count.
- **Expected:** no errors; note channel count (duplicate subscriptions = known minor issue B-11 family — record observation, not auto-fail).
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

### Area 15 — Email delivery `[BLOCKED: verified Resend domain + EMAIL_FROM + Vault service_role_key]`

#### TC-EML-01 · status_change email `[2-ACCT]`
- **Preconditions:** secrets configured (§2 blockers cleared); `[DASH]` `email_logs` visible.
- **Steps:** recruiter shortlists student (TC-PIP-01) → student inbox; `[DASH]` `select * from email_logs order by created_at desc limit 5;`
- **Expected:** email arrives at a **non-owner** address with correct subject/body; `email_logs.status='sent'` with provider id.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-EML-02 · interview_scheduled email `[2-ACCT]`
- **Steps:** schedule interview (TC-PIP-04) → inbox + `email_logs` check (date/time/venue/link in body).
- **Expected:** delivered, details accurate.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-EML-03 · job_approval email `[2-ACCT]`
- **Steps:** admin approves a job (TC-ADM-01) → poster inbox.
- **Expected:** delivered to recruiter/alumni poster.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-EML-04 · application_submitted email (new template) `[2-ACCT]`
- **Steps:** student applies (TC-APP-01) → recruiter inbox + `email_logs.type='application_submitted'`.
- **Expected:** delivered (previously impossible — unknown-type 400).
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-EML-05 · referral_received + recommendation_received emails `[2-ACCT]`
- **Steps:** alumni referral (TC-ALU-02) and faculty recommendation (TC-FAC-02) → respective inboxes + logs.
- **Expected:** both delivered with sender/message context.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-EML-06 · Failure logging (bad recipient simulation) `[DASH]`
- **Preconditions:** `[DASH]` SQL editor access. **Steps:** as service role call `call_send_email('status_change','invalid')` via SQL; check `email_logs` + `audit_logs`.
- **Expected:** failure recorded (`status='failed'`, error text, no secrets/PII beyond recipient); caller transaction unaffected.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-EML-07 · Unauthorized send-email invocation (security) `[DASH]` not required
- **Preconditions:** anon key + URL from app config. **Steps:** `POST /functions/v1/send-email` with (a) anon bearer, (b) no auth header, (c) wrong bearer — body `{"type":"status_change","to":"qa.student@…","data":{"detail":"x"}}`.
- **Expected:** 401 in all cases; **no** email sent; no `email_logs` row.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-EML-08 · call_send_email RPC denied for authenticated users
- **Preconditions:** ACTIVE student token. **Steps:** `POST /rest/v1/rpc/call_send_email` with any args.
- **Expected:** permission denied (EXECUTE revoked in `20261222000001`).
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

### Area 16 — Interview reminder cron `[BLOCKED: CRON_SECRET set to Vault interview_reminders_api_key value]`

#### TC-CRON-01 · Force run succeeds `[DASH]`
- **Preconditions:** interview scheduled <24 h from now for ACTIVE student; reminders not yet sent.
- **Steps:** `[DASH]` SQL: `select cron.job_run('interview-reminders-hourly');` then `select * from cron.job_run_details where jobid=(select jobid from cron.job where jobname='interview-reminders-hourly') order by start_time desc limit 3;`
- **Expected:** latest run succeeded; student has “Upcoming interview reminder” notification with date/time/link.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-CRON-02 · Dedupe — second run is a no-op `[DASH]`
- **Steps:** force run again; count reminder notifications for that user/interview; check `interview_reminders`.
- **Expected:** exactly one reminder notification + one dedupe row.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-CRON-03 · Unauthorized direct invocation `[DASH]` not required
- **Steps:** `POST /functions/v1/interview-reminders` with (a) anon apikey, (b) wrong `x-cron-secret`, (c) no headers.
- **Expected:** 401 each time; no new notifications created.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-CRON-04 · Hourly schedule health `[DASH]`
- **Steps:** `[DASH]` Database → Cron (or SQL): confirm job `interview-reminders-hourly` active, schedule `0 * * * *`; review last 24 h of `cron.job_run_details` statuses.
- **Expected:** hourly successes post-`CRON_SECRET` fix; any 401-era failures explained by deployment time.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

### Area 17 — Placement record creation and analytics (B-04)

#### TC-PLC-01 · SELECTED creates exactly one placement `[2-ACCT]` + `[DASH]` verify
- **Preconditions:** SHORTLISTED application owned by recruiter. **Steps:** recruiter sets status Selected → `[DASH]` `select * from placements where application_id=<id>;`
- **Expected:** exactly 1 row: correct student/alumni, job, company, `offer_date` = selection date, `salary` null acceptable.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-PLC-02 · Repeated updates never duplicate `[2-ACCT]`
- **Steps:** update the same application repeatedly (Selected→Selected via edits; Selected→Shortlisted→Selected).
- **Expected:** count for `application_id` never exceeds 1 at any checked moment.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-PLC-03 · Leaving SELECTED removes placement `[2-ACCT]`
- **Steps:** Selected → Rejected (separate application: Selected → Withdrawn by student `[2-ACCT]` second case).
- **Expected:** placement deleted in both cases; reports (§12/TC-FAC-05) reflect removal.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-PLC-04 · Direct placement writes denied `[2-ACCT]`
- **Preconditions:** student and recruiter sessions. **Steps:** each attempts `POST /rest/v1/placements` with plausible payload.
- **Expected:** RLS denial for both (admin-only write policy; creation is trigger-only for them).
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-PLC-05 · Analytics reflect placements `[2-ACCT]` + `[DASH]`
- **Preconditions:** ≥2 placements across ≥2 companies/departments.
- **Steps:** Admin → Analytics + Reports; Faculty → Reports; `[DASH]` compare against `select company_id, count(*) from placements group by 1;`
- **Expected:** card counts (placement records, by-company, by-department, by-year) match SQL; no console chart errors.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-PLC-06 · Alumni placement counting `[2-ACCT]`
- **Preconditions:** alumni application selected by poster/recruiter.
- **Steps:** check placement row (`student_id` null, `applicant_user_id` set) and its presence in company/job-grouped stats.
- **Expected:** counted in company/job totals; department grouping degrades gracefully (no crash/blank rows).
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

### Area 18 — Responsive layout and accessibility

#### TC-UI-01 · 360 px pass — student flows
- **Preconditions:** mobile viewport 360×740 (DevTools device toolbar). **Steps:** login → dashboard → jobs list/detail → applications → profile; check tables/cards/modals.
- **Expected:** no horizontal page scroll, no clipped primary actions, drawer/nav usable.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-UI-02 · 360 px pass — recruiter/admin tables
- **Steps:** recruiter Applicants; admin Users/Jobs/Reports at 360 px.
- **Expected:** tables scroll within their container or stack; action buttons reachable; record any page (known risk: several admin pages have no `sm:` classes).
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-UI-03 · Keyboard-only core journey
- **Steps:** keyboard only: Tab through login → dashboard → jobs → job detail → apply modal (open with Enter, Esc closes) → messages.
- **Expected:** visible focus at every step; logical order; no keyboard traps; modals/dialogs operable.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-UI-04 · Contrast & zoom spot-check
- **Steps:** 200% browser zoom on dashboard + a form page; spot-check muted text/badges contrast.
- **Expected:** layout survives zoom; no essential text below readable contrast (record specific failures with screenshots).
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-UI-05 · Loading / empty / error states
- **Preconditions:** throttle network (Slow 3G) + a filter combination with zero results.
- **Steps:** load dashboard throttled; search with nonsense keyword; (optional) block API host in DevTools to force failure on Admin Jobs/Companies pages.
- **Expected:** loading indicators shown; friendly empty states; on forced failure, error + retry where implemented — record which pages still show silent-empty lists (known B-05 remainder) as FAILs with page names.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-UI-06 · Console cleanliness across core journey
- **Steps:** run TC-AUTH-05 → TC-APP-01 → TC-PIP-04 with console open; export/copy console log.
- **Expected:** no uncaught errors/red warnings attributable to the app (third-party noise noted separately).
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

### Annex — Dashboard/ops checks (from audit §12 item 11)

#### TC-OPS-01 · Supabase Auth rate limits `[DASH]`
- **Steps:** Dashboard → Authentication → Rate Limits: record email-signup, sign-in, token-refresh limits; attempt 6 rapid failed logins.
- **Expected:** limits enabled (not “unlimited” demo-off); throttling observed/recorded.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-OPS-02 · Vercel env + deployment `[DASH]`
- **Steps:** Vercel → Settings → Environment Variables: confirm `VITE_SUPABASE_URL`, `VITE_SUPABASE_ANON_KEY` set for Production; confirm deployed commit includes B-01…B-04 frontend changes; redeploy if stale.
- **Expected:** production env present; live site matches repo HEAD functionality.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-OPS-03 · Backups/PITR `[DASH]`
- **Steps:** Dashboard → Database → Backups: record plan + latest restore point/PITR window.
- **Expected:** backups enabled with a recent restore point (record actual plan limits).
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

#### TC-OPS-04 · Migration inventory `[DASH]`
- **Steps:** `supabase migration list` (or Dashboard): confirm `20261221000001`, `20261222000001`, `20261223000001` show as applied remotely; none pending.
- **Expected:** 33/33 local = remote.
- **Actual result:** **Result:** ☐ PASS ☐ FAIL

---

## 4. Entry / exit criteria

- **Entry:** §2 accounts provisioned; TC-STAT-06 done; blockers for §15/§16 either cleared or explicitly accepted as environment defects; test data (jobs/applications) seeded via UI flows above (no direct prod-data edits except `[DASH]` verification reads and TC-PLC/TC-EML SQL checks).
- **Exit (manual QA pass):** all non-blocked tests PASS, or every FAIL has a filed defect with severity; no open Critical/High defects (automatic fails: TC-ESC-02/04, TC-STAT-03, TC-EDM/TC-EML-07/08 security tests, TC-DUP, TC-PLC-04).
- **Known expected FAILs at plan time** (record, don't surprise): TC-PWD-04 (no resend), TC-ALU-04 (alumni events view-only), parts of TC-UI-05 (silent-empty admin lists, B-05 remainder).

## 5. Defect report template

```
Title: [<TestID>] <short symptom>
Severity: Critical/High/Medium/Low   Audit ref: B-xx / TC-xx
Environment: <APP_URL>, browser, account role/status, commit
Steps: …  Expected: …  Actual: …  Evidence: screenshot/log/SQL output (attach)
```

## 6. Execution log

| Date | Tester | Build/commit | Areas executed | Blockers |
|---|---|---|---|---|
|  |  |  |  |  |
