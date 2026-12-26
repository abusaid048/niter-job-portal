// Shared profile-completeness definitions — the single frontend mirror of
// the database's profile_completeness() items (see migration
// 20261012000001). Student and Alumni intentionally differ:
//
//   Student (9 items): student_id+department (combined), session, phone,
//     bio-or-links, education, skills, experience, projects, CV.
//   Alumni (8 items): student_id, graduation_year, department,
//     current_company, current_position, industry, linkedin_url, bio.
//     (Alumni education/skills/experience/projects/CVs do NOT count.)
//
// Percent uses Math.round to match the DB's round() exactly. The hook in
// hooks/useProfiles.js prefers the authoritative RPC percentage and
// falls back to this local calculation when the RPC is unavailable.

function nonEmpty(v) {
  return v != null && String(v).trim() !== ''
}

export function studentChecks(profile, counts = {}) {
  return [
    { label: 'Student ID & department', done: Boolean(nonEmpty(profile?.student_id) && nonEmpty(profile?.department)) },
    { label: 'Session', done: nonEmpty(profile?.session) },
    { label: 'Phone number', done: nonEmpty(profile?.phone) },
    { label: 'Bio or links', done: Boolean(nonEmpty(profile?.bio) || nonEmpty(profile?.github_url) || nonEmpty(profile?.linkedin_url)) },
    { label: 'Education', done: (counts.education ?? 0) > 0 },
    { label: 'Skills', done: (counts.skills ?? 0) > 0 },
    { label: 'Experience', done: (counts.experience ?? 0) > 0 },
    { label: 'Projects', done: (counts.projects ?? 0) > 0 },
    { label: 'CV', done: (counts.cvs ?? 0) > 0 },
  ]
}

export function alumniChecks(profile) {
  return [
    { label: 'Student ID', done: nonEmpty(profile?.student_id) },
    { label: 'Graduation year', done: profile?.graduation_year != null && String(profile.graduation_year).trim() !== '' },
    { label: 'Department', done: nonEmpty(profile?.department) },
    { label: 'Current company', done: nonEmpty(profile?.current_company) },
    { label: 'Current position', done: nonEmpty(profile?.current_position) },
    { label: 'Industry', done: nonEmpty(profile?.industry) },
    { label: 'LinkedIn', done: nonEmpty(profile?.linkedin_url) },
    { label: 'Bio', done: nonEmpty(profile?.bio) },
  ]
}

export function percentFromChecks(checks) {
  const done = checks.filter((c) => c.done).length
  return {
    checks,
    done,
    total: checks.length,
    percent: checks.length ? Math.round((done / checks.length) * 100) : 0,
  }
}

export const PROFILE_COMPLETION_THRESHOLD = 70
