# Front Matter

<div align="center">

**NITER Job Portal: A Web-Based University Career and Recruitment Platform**

A final-year project report submitted in partial fulfilment of the requirements
for the degree of [TODO: degree name]

**Submitted by**

[TODO: student name] — Roll: [TODO: roll number]

[TODO: student name] — Roll: [TODO: roll number]

**Supervised by**

[TODO: supervisor name and designation]

**Department of Computer Science and Engineering**

**National Institute of Textile Engineering and Research (NITER)**

**Session: [TODO: academic session]**

**Date: [TODO: submission date]**

</div>

\newpage

## Declaration

We declare that this report, titled "NITER Job Portal: A Web-Based University
Career and Recruitment Platform", is our own work carried out during the final
year [TODO: confirm academic session]. It is based on a system designed,
implemented, and documented by us, except where the contributions of others are
explicitly acknowledged or cited. This report has not been submitted elsewhere
for any degree or qualification.

[TODO: student name] — [TODO: roll number] — Signature: ______________ Date: ______

[TODO: student name] — [TODO: roll number] — Signature: ______________ Date: ______

## Certificate

This is to certify that the project entitled "NITER Job Portal: A Web-Based
University Career and Recruitment Platform" was carried out by
[TODO: student name(s) with roll number(s)] under my supervision as a
final-year project in the Department of Computer Science and Engineering,
National Institute of Textile Engineering and Research (NITER).

Supervisor: [TODO: supervisor name, designation] — Signature: ______________ Date: ______

Head of Department: [TODO: head of department name] — Signature: ______________ Date: ______

## Acknowledgement

We express our gratitude to our supervisor [TODO: supervisor name] for guidance
throughout this project, to the faculty members and career office staff of
NITER whose requirements informed the system design, and to the students,
alumni, and recruiters whose expected workflows shaped the five-role model
adopted here. We also thank the maintainers of the open-source technologies
used in this project — React, Vite, Supabase, and PostgreSQL — whose official
documentation supported the implementation.

## Abstract

Universities commonly manage placements through fragmented channels: notice
boards, personal email, spreadsheets, and informal messaging. Such arrangements
make vacancy circulation slow, applicant screening opaque, and placement
statistics difficult to compile. This report presents the NITER Job Portal, a
web-based career and recruitment platform that unifies these activities for
five roles — students, alumni, faculty, recruiters, and administrators — behind
one role-based interface. The system allows students and alumni to maintain
profiles and apply for jobs only when profile completeness reaches at least 70
percent, a rule enforced by a database trigger rather than by the interface
alone. Recruiters manage company profiles, post jobs for administrative
approval, screen and shortlist applicants, and schedule interviews. Faculty
verify student profiles, recommend students, and organise career events.
Alumni post verified vacancies and refer students. Administrators approve
users, companies, and jobs, and monitor applications, interviews, events, and
analytics. The platform is implemented with React and Vite on the client and
Supabase (PostgreSQL, Row Level Security, Auth, Storage, Realtime, and Edge
Functions) as the backend, hosted on Vercel. Security is enforced in the
database through Row Level Security policies, a signup role allowlist, and
guards on privileged columns. Automated unit tests are not yet present; the
report records honestly what was verified by lint, build, and code review, and
lists the manual tests still required.

**Keywords:** job portal; university placement; role-based access control; Row
Level Security; Supabase; React; recruitment workflow.

## List of Figures

Figure 3.1 Use case diagram · Figure 4.1 System architecture · Figure 4.2 ER
diagram — identity and profiles · Figure 4.3 ER diagram — recruitment core ·
Figure 4.4 ER diagram — engagement and communication · Figure 4.5 Application
status workflow · Figure 4.6 Job approval workflow · Figure 4.7 Sequence
diagram — applying for a job · Figure 4.8 Sequence diagram — shortlisting and
interview scheduling · Figure 4.9 Notification and email design · Figures
8.1–8.28 System screenshots (Chapter 8).

## List of Tables

Table 3.1 Actors and responsibilities · Tables 3.2–3.6 Functional requirements
by role · Table 3.7 Non-functional requirements · Table 3.8 Key use cases ·
Table 4.1 Data dictionary (main tables) · Table 5.1 Development environment ·
Table 6.1 Automated checks · Table 6.2 Functional test cases · Table 6.3
Security test cases · Table 8.1 Objectives versus achievement · Table A.1
Route summary · Table A.2 Table summary.

## Abbreviations

| Abbreviation | Meaning |
| --- | --- |
| API | Application Programming Interface |
| CI | Continuous Integration |
| CRUD | Create, Read, Update, Delete |
| CSS | Cascading Style Sheets |
| CV | Curriculum Vitae |
| JWT | JSON Web Token |
| NITER | National Institute of Textile Engineering and Research |
| OTP | One-Time Password |
| RBAC | Role-Based Access Control |
| RPC | Remote Procedure Call |
| RLS | Row Level Security |
| SPA | Single-Page Application |
