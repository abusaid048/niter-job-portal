# Chapter 3: Requirements Analysis

## 3.1 Actors

**Table 3.1: Actors and responsibilities**

| Actor | Responsibility in the system |
| --- | --- |
| Student | Builds a profile and CV, searches jobs, applies (≥70% complete), tracks applications, registers for events, messages recruiters |
| Alumni | Builds an alumni profile, searches and applies for jobs, posts vacancies for approval, refers students, screens applicants for own posts |
| Recruiter | Manages a verified company profile, posts jobs for approval, screens and shortlists applicants, schedules interviews, requests campus drives |
| Faculty | Verifies student profiles, recommends students, creates events, views placement reports |
| Admin | Approves or suspends users, verifies companies, approves jobs, manages events and campus requests, views analytics |
| System (automatic) | Enforces the completeness gate and privilege guards, sends notifications and email, creates placement records, reminds interviewees |

## 3.2 Functional requirements

Requirements below are taken from the implemented routes in
`client/src/App.jsx` and the planning document; each requirement corresponds
to code that exists in the repository.

**Table 3.2: Student requirements**

| ID | Requirement |
| --- | --- |
| FR-S1 | Register and log in as STUDENT; password reset and email verification flows |
| FR-S2 | Maintain profile: personal details, social links, education, skills, experience, projects |
| FR-S3 | Upload, replace, and delete CVs in private storage; view completeness checklist |
| FR-S4 | Search and filter published jobs; view job details including company and requirements |
| FR-S5 | Apply for a job only if profile completeness ≥ 70% (database-enforced); duplicate application rejected |
| FR-S6 | Track application status through a staged pipeline (Applied → … → Selected) |
| FR-S7 | View scheduled interviews; register for and cancel event attendance |
| FR-S8 | Receive in-app and email notifications for status changes, interviews, referrals, and recommendations |

**Table 3.3: Alumni requirements**

| ID | Requirement |
| --- | --- |
| FR-A1 | Maintain alumni profile (graduation year, current company/position, industry, links) with its own completeness checklist |
| FR-A2 | Search jobs and apply under the same 70% gate as students |
| FR-A3 | Post a vacancy (created as DRAFT with source ALUMNI) and submit it for approval |
| FR-A4 | View applicants for own approved posts and review applicant detail |
| FR-A5 | Refer an eligible student to a job; track sent referrals |
| FR-A6 | Withdraw own application; receive notifications and messages |

**Table 3.4: Recruiter requirements**

| ID | Requirement |
| --- | --- |
| FR-R1 | Create and edit company profile; verification status shown read-only |
| FR-R2 | Create/edit jobs as DRAFT, submit for approval, close/reopen or delete closed jobs, edit and repost |
| FR-R3 | View applicants per job with filters; open applicant detail with CV review |
| FR-R4 | Shortlist, reject, or select candidates, individually or in bulk |
| FR-R5 | Schedule single/bulk interviews with date, time, venue or meeting link |
| FR-R6 | Request campus recruitment drives with eligibility criteria |
| FR-R7 | Message candidates; receive application and approval notifications |

**Table 3.5: Faculty requirements**

| ID | Requirement |
| --- | --- |
| FR-F1 | Maintain own faculty profile |
| FR-F2 | Browse students and review a full student profile |
| FR-F3 | Verify or unverify a student account |
| FR-F4 | Recommend a student for a job |
| FR-F5 | Create and manage career events and view registrations |
| FR-F6 | View placement/employment reports |

**Table 3.6: Administrator and shared requirements**

| ID | Requirement |
| --- | --- |
| FR-AD1 | Approve, suspend, or reactivate users; verify recruiters/companies |
| FR-AD2 | Approve, reject, close, or remove jobs; verify or reject companies |
| FR-AD3 | Monitor all applications and interviews (read-only); manage events and campus requests |
| FR-AD4 | View analytics (jobs by department/type, applications over time, placement rate) |
| FR-SH1 | All roles: internal one-to-one messaging with unread badges and realtime delivery |
| FR-SH2 | All roles: notification centre with bell, unread count, read/delete, realtime updates |
| FR-SH3 | Suspended or pending accounts cannot use role-protected data (ACTIVE-only enforcement) |

## 3.3 Non-functional requirements

**Table 3.7: Non-functional requirements**

| ID | Requirement | How addressed |
| --- | --- | --- |
| NFR-1 | Security: authorisation enforced server-side, never client-only | PostgreSQL RLS on all 34 tables; privilege-column guard |
| NFR-2 | No privilege escalation at signup | Database role allowlist; ADMIN excluded |
| NFR-3 | Privacy: users see only permitted rows | Own-row and role policies; private storage bucket with signed URLs |
| NFR-4 | Performance: fast first load | Route-level lazy loading; indexed FK columns |
| NFR-5 | Usability: consistent role dashboards, inline feedback | DaisyUI components; empty/error states (improved after audit) |
| NFR-6 | Reliability: notifications on every major transition | Database triggers + hourly reminder cron |
| NFR-7 | Maintainability: changes via versioned migrations | 34 numbered SQL migrations; CI lint+build on every push |
| NFR-8 | Portability: deployable without a custom backend server | Static SPA on Vercel + managed Supabase backend |

## 3.4 Use case diagram

Figure 3.1 summarises the actor–use-case relationships. The same diagram is
stored as `diagrams/use_case.mmd`.

```mermaid
flowchart LR
    ST[Student] --> UC2[Complete profile and CV]
    ST --> UC3[Search jobs and apply]
    AL[Alumni] --> UC4[Post job for approval]
    AL --> UC7[Refer student]
    RE[Recruiter] --> UC5[Screen, shortlist, schedule interview]
    FA[Faculty] --> UC6[Verify / recommend student]
    AD[Admin] --> UC8[Approve users, companies, jobs]
    ST --> UC10[Messages and notifications]
    RE --> UC10
    FA --> UC9[Events and campus drives]
    AD --> UC9
```

**Figure 3.1: Use case diagram**

## 3.5 Key use cases

**Table 3.8: Key use cases**

| ID | Use case | Actors | Summary |
| --- | --- | --- | --- |
| UC-01 | Register with a permitted role | Student, Alumni, Recruiter, Faculty | Signup metadata role passes through the database allowlist; unknown or ADMIN values become STUDENT |
| UC-02 | Complete profile to ≥70% | Student, Alumni | Checklist items are completed until the computed percentage reaches the threshold |
| UC-03 | Apply for a job | Student, Alumni | System verifies published status, deadline, uniqueness, and completeness in the database before inserting the application |
| UC-04 | Post and approve a job | Recruiter/Alumni → Admin | DRAFT → PENDING_APPROVAL → PUBLISHED or REJECTED; poster is notified |
| UC-05 | Shortlist and schedule interview | Recruiter | Status changes notify the applicant; interview insert notifies and may generate email |
| UC-06 | Select a candidate | Recruiter/Admin | Status SELECTED automatically creates exactly one placement record |
| UC-07 | Verify and recommend a student | Faculty | Verification flag changes under guard rules; recommendation notifies the student |
| UC-08 | Refer a student | Alumni | Referral insert notifies the referred student |

## 3.6 Feasibility

Technical feasibility is high: the team used a managed backend (Supabase) so
no custom server had to be operated, and the client is a static single-page
application. Economic feasibility is favourable for an institutional pilot
because both hosting tiers offer free starter tiers, although production use
requires a verified email domain and paid-tier consideration for backups.
Operational feasibility depends on an administrator approving accounts, jobs,
and companies; the dashboard queues these pending items. The principal risk
identified in the audit — that browser-only checks could be bypassed — was
mitigated by moving the critical rules (role allowlist, privileged columns,
completeness gate, ACTIVE-status enforcement) into the database.
