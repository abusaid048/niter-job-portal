# Chapter 1: Introduction

## 1.1 Background

A university career service must connect three groups that rarely share one
information system: students seeking employment, employers seeking candidates,
and the institution responsible for verification and records. When vacancies,
applications, and interviews circulate through notice boards, personal email,
and spreadsheets, information is duplicated, deadlines are missed, and
placement statistics cannot be compiled reliably [14]. Prior studies of
placement-cell systems likewise describe fragmented manual processes as the
central problem to be solved [12], [13].

The NITER Job Portal addresses this problem for the National Institute of
Textile Engineering and Research (NITER). It is a single web platform in which
students, alumni, faculty, recruiters, and administrators each work through a
role-specific interface, while shared data — users, companies, jobs,
applications, interviews, events, messages, and notifications — is held in one
PostgreSQL database under Row Level Security [5], [6].

## 1.2 Problem statement

At the time of planning, the following problems were identified from the
project planning document (`NITER_Job_Portal_Project_Planning.md`):

1. There was no central place where verified vacancies could be published and
   searched by students and alumni.
2. Recruiters had no structured way to receive applications, shortlist
   candidates, or schedule interviews.
3. Faculty had no tool to verify student profiles, recommend students, or view
   placement outcomes.
4. Alumni had no channel to post vacancies from their organisations or refer
   students.
5. Administrators had no unified view for approving users, companies, and jobs
   or for producing placement statistics.
6. Communication about status changes depended on manual follow-up, so
   applicants often learned outcomes late or not at all.

## 1.3 Objectives

The project objectives, derived from the planning document and verified against
the implemented system, are:

1. To provide secure, role-based accounts for students, alumni, faculty,
   recruiters, and administrators, with self-registration restricted so that
   no user can create an administrative account.
2. To let students and alumni build complete profiles (education, skills,
   experience, projects, CV) and to require at least 70% profile completeness
   before applying, enforced in the database.
3. To let recruiters manage a company profile and post jobs through an
   administrative approval workflow (draft, pending approval, published).
4. To support application tracking, shortlisting, and interview scheduling
   with in-app and email notifications.
5. To let faculty verify students, recommend them, organise events, and view
   placement reports.
6. To let alumni post vacancies for approval and refer students to jobs.
7. To give administrators control over users, companies, jobs, campus drives,
   events, reports, and analytics.
8. To create a placement record automatically when an application is selected,
   so institutional statistics reflect real outcomes.

## 1.4 Scope

In scope (implemented and verified in code): five-role authentication and
authorisation; student, alumni, faculty, recruiter, and company profiles; CV
upload to private storage; job posting, search, filtering, and administrative
approval; applications with the 70% completeness gate; applicant screening,
shortlisting, and bulk actions; interview scheduling with hourly reminders;
faculty verification and recommendation; alumni referrals and job posting;
career events and registration; campus recruitment requests; internal
messaging; in-app notifications with realtime updates; transactional email via
database triggers; and administrative dashboards with analytics charts.

Out of scope for this version: automated unit and end-to-end tests (absent,
see Chapter 6), a dedicated internship board (internships are posted through
the job `employment_type`), saved jobs and job alerts, public company pages,
report export, structured interview feedback and offer letters, video
interviewing, payments, and AI-based matching. These are recorded as future
work in Chapter 8, following `docs/IMPLEMENTATION_PLAN.md`.

## 1.5 Methodology

The project followed an iterative, module-by-module methodology consistent
with the planning document's roadmap: database design first, then
authentication and role permissions, then the student, job, application,
recruiter, interview, faculty, alumni, and admin modules, followed by
notifications, messaging, and analytics. Each module was implemented against
the PostgreSQL schema and Row Level Security policies, so that authorisation
is enforced by the database and not only by hiding interface elements [6],
[15]. Documentation and audit documents (`docs/AUDIT_REPORT.md`,
`docs/IMPLEMENTATION_PLAN.md`, `docs/PROJECT_STATUS_AUDIT.md`) were maintained
alongside the code, and security findings from the October 2026 audit were
fixed through new migrations in December 2026. Testing combined automated
lint and production-build checks in continuous integration with code review;
browser-level manual testing remains outstanding and is reported honestly in
Chapter 6.

## 1.6 Report organisation

Chapter 2 reviews related categories of systems and the technologies adopted.
Chapter 3 analyses requirements by role. Chapter 4 presents the system design,
including architecture, data model, security, and workflows. Chapter 5
describes the implementation. Chapter 6 reports testing, distinguishing what
was executed from what was verified only by code review. Chapter 7 presents
results and screenshots. Chapter 8 concludes and lists future work. References
and appendices follow.
