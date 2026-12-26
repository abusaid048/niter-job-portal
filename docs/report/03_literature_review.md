# Chapter 2: Literature Review

## 2.1 Categories of related systems

This review considers categories of systems rather than named commercial
products, because the design decisions of the NITER Job Portal — five roles,
approval workflows, database-enforced completeness, and trigger-based
notification — are best understood against functional categories. Four
categories dominate the literature and practice.

First, **training and placement cell management systems** automate the records
of a university placement office: student registration, company registration,
vacancy circulation, application tracking, and placement statistics. Acharya
[12] describes such a system aimed at reducing manual record-keeping in a
placement cell, and a 2025 study of a college placement management system built
on the MERN stack reports the same core entities — students, companies, jobs,
applications, and drives [13]. Both confirm that the essential data model of a
placement system has remained stable while interfaces have moved to the web.

Second, **online recruitment information systems** serve employers directly:
job posting, résumé retrieval, screening, and interview coordination. Cao et
al. [14] describe a recruitment information retrieval system in which
employers search candidate records against job requirements, illustrating the
employer-side retrieval problem that applicant filtering addresses in the
present system.

Third, **general web job boards** publish vacancies for anonymous or lightly
registered browsing. They lack institutional verification, faculty oversight,
and placement outcome records, which distinguishes them from a university
portal. The NITER Job Portal deliberately follows the placement-system
category: accounts are verified, jobs require administrative approval, and
selection creates a placement record.

Fourth, **access-control research** underpins multi-role portals. The RBAC
model formalises permissions as roles assigned to users, simplifying
administration compared with per-user permission lists [15], [16], [17]. The
present system implements RBAC at two layers: route guards in the client, and
— more importantly — PostgreSQL Row Level Security policies evaluated from the
caller's role and account status [5], [6].

## 2.2 Feature-category comparison

Table 2.1 compares feature categories across the systems above. It is a
category comparison, not a product comparison; no commercial product is
evaluated.

**Table 2.1: Feature categories in related systems**

| Feature category | Placement-cell systems [12], [13] | Online recruitment systems [14] | General job boards | NITER Job Portal |
| --- | --- | --- | --- | --- |
| Student profiles and CVs | Yes | Resume databases | Basic accounts | Yes, with completeness gate |
| Employer/company management | Company registration | Employer accounts | Company pages | Yes, with verification |
| Vacancy approval by institution | Sometimes | No | No | Yes (all non-admin posts) |
| Application tracking | Yes | Yes | Limited | Yes, staged pipeline |
| Interview scheduling | Sometimes | Yes | No | Yes, with reminders |
| Faculty verification/recommendation | Sometimes | No | No | Yes |
| Alumni posting and referrals | Rare | No | No | Yes |
| Notifications (in-app/email) | Email, limited | Email | Email alerts | Trigger-based in-app + email |
| Policy enforcement layer | Application code | Application code | Application code | Database RLS + triggers |
| Placement outcome records | Statistics | No | No | Auto-created on selection |

## 2.3 Observations guiding this design

Three observations from the literature shaped the design. First, placement
systems succeed when the student record is trustworthy; hence faculty
verification and the 70% completeness gate, enforced in the database so that
interface checks cannot be bypassed [6]. Second, employer-side value comes
from retrieval — filtering applicants by department, skills, and status —
which the recruiter module provides [14]. Third, multi-role systems must
treat authorisation as a data-layer property, not a display property; RBAC
research and PostgreSQL documentation both support evaluating permissions
where the data resides [5], [15]. Finally, notification is not an add-on:
status changes, interviews, referrals, and recommendations only become useful
to applicants when a trigger notifies them immediately, which the present
design implements in the database (Chapter 4).

## 2.4 Technology background

The client uses React [1] with Vite [2] for fast development builds, React
Router for guarded routes, Tailwind CSS [7] and DaisyUI [8] for interface
components, and Recharts for analytics. The backend uses Supabase [3] —
PostgreSQL [4] with Row Level Security [6], Auth, Storage, Realtime, and Edge
Functions — with Resend [9] for transactional email, Vercel [10] for hosting,
and GitHub Actions [11] for continuous integration. Chapter 5 details how
these technologies were applied.
