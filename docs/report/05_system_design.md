# Chapter 4: System Design

## 4.1 Architecture

The system follows a managed-backend architecture (Figure 4.1, stored as
`diagrams/architecture.mmd`). A React single-page application is served
statically from Vercel and talks directly to Supabase: PostgreSQL for data,
Auth for identity, Storage for private CV files, and Realtime for
notifications and messages. There is no bespoke application server; business
rules that must not be bypassed live in the database as constraints, RLS
policies, triggers, and SECURITY DEFINER functions [3], [4], [6]. Two Edge
Functions handle email delivery and interview reminders, invoked only by the
database (service-role key via `pg_net`) or by an hourly `pg_cron` job [3].

```mermaid
flowchart TB
    U[Browser user (5 roles)] --> SPA[React SPA on Vercel<br/>guarded routes, lazy chunks]
    SPA -->|REST, Auth, Storage| SB[Supabase]
    SB --> DB[(PostgreSQL: RLS, triggers, RPCs)]
    DB -->|call_send_email pg_net| EF[send-email Edge Function]
    EF --> RES[Resend]
    CRON[pg_cron hourly] --> IR[interview-reminders]
    IR --> DB
```

**Figure 4.1: System architecture**

Client state is held in an `AuthProvider` context and three hooks
(`useAuth`, `useProfiles`, `useMessages`). Route guards
(`ProtectedRoute`) mirror the database rules for usability, but the database
remains authoritative [1], [6].

## 4.2 Data model

Figures 4.2–4.4 split the entity-relationship diagram by module
(`diagrams/er_identity.mmd`, `er_recruitment.mmd`, `er_engagement.mmd`).
The full schema of 34 tables is summarised in Appendix Table A.2; Table 4.1
documents only the ten main tables.

```mermaid
erDiagram
    USERS ||--|| STUDENTS : "user_id unique"
    USERS ||--|| ALUMNI : "user_id unique"
    USERS ||--|| RECRUITERS : "user_id unique"
    USERS ||--|| FACULTY : "user_id unique"
    COMPANIES ||--o{ RECRUITERS : "company_id"
```

**Figure 4.2: ER diagram — identity and profiles**

```mermaid
erDiagram
    COMPANIES ||--o{ JOBS : "company_id"
    JOBS ||--o{ APPLICATIONS : "job_id"
    STUDENTS ||--o{ APPLICATIONS : "student_id"
    APPLICATIONS ||--o{ INTERVIEWS : "application_id"
    APPLICATIONS ||--|| PLACEMENTS : "unique application_id"
```

**Figure 4.3: ER diagram — recruitment core**

```mermaid
erDiagram
    CONVERSATIONS ||--o{ MESSAGES : "conversation_id"
    USERS ||--o{ NOTIFICATIONS : "user_id"
    EVENTS ||--o{ EVENT_REGISTRATIONS : "event_id"
    STUDENTS ||--o{ RECOMMENDATIONS : "student_id"
```

**Figure 4.4: ER diagram — engagement and communication**

**Table 4.1: Data dictionary (main tables)**

| Table | Key columns | Notes |
| --- | --- | --- |
| `users` | `id` PK/FK→auth.users, `email` unique, `role`, `status`, `is_verified` | One row per account; role/status protected by trigger |
| `students` | `user_id` unique, `student_id` unique, `department`, `session`, `cgpa`, `phone` | Profile base; sub-tables hold education/skills/etc. |
| `alumni` | `user_id` unique, `graduation_year`, `current_company`, `current_position`, `is_verified` | Parity sub-tables exist for education/experience/projects/skills/CVs |
| `companies` | `name`, `verification_status`, `created_by` | Verification gates recruiter posting quality |
| `jobs` | `company_id`, `posted_by`, `source_type`, `status`, `deadline`, `employment_type` | DRAFT → PENDING_APPROVAL → PUBLISHED |
| `applications` | `job_id`, `student_id`/`applicant_user_id`, `cv_id`, `status` | Unique per candidate+job; ≥70% gate trigger |
| `interviews` | `application_id`, `interview_date`, `start_time`, `meeting_link`, `status` | Meeting link stored; no video system |
| `notifications` | `user_id`, `title`, `message`, `type`, `is_read` | Written by triggers; realtime to client |
| `events` | `title`, `event_type`, `starts_at`, `capacity`, `created_by` | Registrations in `event_registrations` (unique pair) |
| `placements` | `application_id` unique, candidate/company snapshot | Created automatically on SELECTED |

## 4.3 Security design

Security is designed in layers. (1) **Transport and identity:** Supabase Auth
issues JWTs; the client stores no passwords and reads configuration only from
`VITE_*` environment variables. (2) **Route guards:** `ProtectedRoute`
restricts each dashboard to its role and redirects others. (3) **Row Level
Security:** every table has RLS enabled; policies combine own-row predicates
(`my_student_id()`, `auth.uid()`) with role predicates (`get_user_role()`)
[5], [6]. Since December 2026, `get_user_role()` returns a role only for
ACTIVE accounts and `notify_user()` delivers only to ACTIVE users, so PENDING
or SUSPENDED accounts cannot use role-protected data, while still being able
to read their own `users` row and see the `/account-status` screen.
(4) **Database-enforced rules:** the signup allowlist prevents ADMIN
self-registration; `guard_users_privileged_columns` prevents any non-admin
from changing their own `role` or `status` (and limits `is_verified` changes
to admins or faculty verifying students); the completeness trigger rejects
applications below 70%. (5) **Storage:** the private `uploads` bucket allows
owner CRUD by `storage.objects` policies; recruiters viewing an applicant
receive signed URLs. (6) **Edge-function authorisation:** `send-email`
accepts only the service-role bearer (constant-time comparison);
`interview-reminders` accepts the cron secret or service-role key and fails
closed. RBAC here follows the classic model of roles mediating permissions
[15]–[17], implemented at the data layer rather than only in the interface.

## 4.4 Workflow design

**Application status** (Figure 4.5) moves APPLIED → UNDER_REVIEW →
SHORTLISTED → INTERVIEW_SCHEDULED → SELECTED, with REJECTED, WITHDRAWN, and
EXPIRED as terminal states visible in the student tracker. Selection triggers
placement creation (Section 4.5). **Job approval** (Figure 4.6) requires
every recruiter/alumni post to pass PENDING_APPROVAL; the poster is notified
on approval. No broadcast-to-all-students trigger exists in the migrations —
approval notification goes to the poster only, and this limitation is stated
plainly rather than redesigned on paper.

```mermaid
flowchart LR
    A[APPLIED] --> B[UNDER_REVIEW] --> C[SHORTLISTED] --> D[INTERVIEW_SCHEDULED] --> E[SELECTED]
    B --> R[REJECTED]
    E --> P[Placement created]
```

**Figure 4.5: Application status workflow**

```mermaid
flowchart TD
    D[DRAFT] --> PA[PENDING_APPROVAL] -->|approve| PUB[PUBLISHED]
    PA -->|reject| REJ[REJECTED]
    PUB --> CL[CLOSED]
```

**Figure 4.6: Job approval workflow**

## 4.5 Placement logic

`sync_placement_on_status()` maintains the invariant *a placement exists if
and only if the application is currently SELECTED*: entering SELECTED inserts
one row (unique on `application_id`), leaving SELECTED deletes it, and a
backfill created rows for applications already selected when the migration
ran. This replaced the earlier state in which the `placements` table was read
by reports but never written.

## 4.6 Interaction design (sequence diagrams)

Figure 4.7 shows applying: the client checks completeness for feedback, but
the database trigger is the authority, and duplicate inserts surface PostgreSQL
error 23505 as a friendly message. Figure 4.8 shows shortlisting and interview
scheduling, where each status change and interview insert fires notification
(and email) triggers.

```mermaid
sequenceDiagram
    actor S as Student
    participant UI as JobDetailsPage
    participant DB as PostgreSQL
    S->>UI: Apply with CV
    UI->>DB: fresh completeness check
    alt below 70%
        UI-->>S: inline error
    else at least 70%
        UI->>DB: INSERT application
        DB->>DB: completeness guard trigger
        DB-->>UI: created / duplicate error
    end
```

**Figure 4.7: Sequence diagram — applying for a job**

```mermaid
sequenceDiagram
    actor R as Recruiter
    participant DB as PostgreSQL
    actor S as Student
    R->>DB: UPDATE status SHORTLISTED
    DB->>DB: status-change trigger notifies applicant
    R->>DB: INSERT interview
    DB->>DB: interview trigger + email call
    DB-->>S: notification (realtime + email attempt)
```

**Figure 4.8: Sequence diagram — shortlisting and interview scheduling**

## 4.7 Notification and email design

Figure 4.9 summarises the design. Database triggers are the single source of
notifications: application submitted, status change, interview scheduled,
job approved (poster), referral created, recommendation created, and new
message [3]. `notify_user` inserts an in-app row for ACTIVE recipients only;
Realtime `postgres_changes` subscriptions in `useProfiles` and `useMessages`
push the change to the bell and pages without polling. The same triggers call
`call_send_email()` (pg_net) with the service-role key; the `send-email`
function renders a template, sends via Resend, and logs the outcome in
`email_logs`. The browser never calls `send-email` directly — `utils/email.js`
is an intentional no-op stub. Interview reminders are separate: an hourly
`pg_cron` job invokes `interview-reminders`, which notifies interviews
starting within 24 hours exactly once (deduplicated by the
`interview_reminders` ledger). Until a real domain is verified in Resend, the
function falls back to Resend's test sender, which delivers only to the
account owner's address; this limitation is carried into Chapters 6 and 8.

```mermaid
flowchart TD
    E[Domain event] --> T[DB trigger]
    T --> N[notifications row if ACTIVE]
    N --> RT[Realtime to client]
    T --> CE[call_send_email service-role]
    CE --> SE[send-email function] --> RES[Resend + email_logs]
    CRON[hourly cron] --> IR[interview-reminders] --> N
```

**Figure 4.9: Notification and email design**

## 4.8 User-interface principles

Each role receives a dedicated dashboard layout with role-specific navigation.
Design principles applied across the 45 pages are: statistics and pending
actions first; consistent badges for statuses (labels and colours centralised
in `utils/labels.js`); inline flash/error feedback instead of blocking alerts
(after the audit fix); empty states with guidance; confirmation for deletes;
and disabled submit buttons while requests are in flight. The interface uses
Tailwind CSS with DaisyUI components and Lucide icons [7], [8], and is
responsive across screen sizes. Known interface debt — duplicated profile-page
components and free-text numeric fields without range validation — is recorded
in Chapter 7 rather than hidden.
