-- ============================================================
-- 70% eligibility: own-user-only profile_completeness RPC
--
-- Approved plan (Dec 2026):
--   * Student completion = existing 9-item DB definition (unchanged).
--   * Alumni completion  = existing 8-item DB definition (unchanged);
--     alumni education/skills/experience/projects/CVs do NOT count.
--   * Authenticated users may retrieve ONLY their own score:
--     p_user_id must equal auth.uid(). No Admin/Faculty exception
--     (no existing documented requirement for cross-user scores).
--   * SECURITY DEFINER + SET search_path = public preserved; all
--     object references schema-qualified (public.*).
--   * EXECUTE: granted to authenticated only; revoked from
--     PUBLIC and anon.
--   * guard_application_completeness (INSERT trigger, >=70% rule)
--     is UNCHANGED. Its internal call passes the applicant's own
--     id, and auth.uid() inside a SECURITY DEFINER function still
--     reflects the caller's JWT, so the guard admits it; system
--     contexts with auth.uid() IS NULL are also admitted.
-- Apply with: supabase db push  (NOT pushed as part of this change)
-- ============================================================

CREATE OR REPLACE FUNCTION public.profile_completeness(p_user_id uuid)
 RETURNS integer
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
select case
    when auth.uid() is not null
      and p_user_id is distinct from auth.uid()
    then 0
    when exists (
      select 1
      from public.students
      where user_id = p_user_id
    ) then (
      select round(
          (
            (
              case
                when coalesce(btrim(s.student_id), '') <> ''
                and coalesce(btrim(s.department), '') <> '' then 1
                else 0
              end
            ) + (
              case
                when coalesce(btrim(s.session), '') <> '' then 1
                else 0
              end
            ) + (
              case
                when coalesce(btrim(s.phone), '') <> '' then 1
                else 0
              end
            ) + (
              case
                when coalesce(btrim(s.bio), '') <> ''
                or coalesce(btrim(s.github_url), '') <> ''
                or coalesce(btrim(s.linkedin_url), '') <> '' then 1
                else 0
              end
            ) + (
              case
                when exists (
                  select 1
                  from public.education
                  where student_id = s.id
                ) then 1
                else 0
              end
            ) + (
              case
                when exists (
                  select 1
                  from public.student_skills
                  where student_id = s.id
                ) then 1
                else 0
              end
            ) + (
              case
                when exists (
                  select 1
                  from public.experience
                  where student_id = s.id
                ) then 1
                else 0
              end
            ) + (
              case
                when exists (
                  select 1
                  from public.projects
                  where student_id = s.id
                ) then 1
                else 0
              end
            ) + (
              case
                when exists (
                  select 1
                  from public.cvs
                  where student_id = s.id
                ) then 1
                else 0
              end
            )
          ) * 100.0 / 9
        )::integer
      from public.students s
      where s.user_id = p_user_id
      limit 1
    )
    when exists (
      select 1
      from public.alumni
      where user_id = p_user_id
    ) then (
      select round(
          (
            (
              case
                when coalesce(btrim(a.student_id), '') <> '' then 1
                else 0
              end
            ) + (
              case
                when a.graduation_year is not null then 1
                else 0
              end
            ) + (
              case
                when coalesce(btrim(a.department), '') <> '' then 1
                else 0
              end
            ) + (
              case
                when coalesce(btrim(a.current_company), '') <> '' then 1
                else 0
              end
            ) + (
              case
                when coalesce(btrim(a.current_position), '') <> '' then 1
                else 0
              end
            ) + (
              case
                when coalesce(btrim(a.industry), '') <> '' then 1
                else 0
              end
            ) + (
              case
                when coalesce(btrim(a.linkedin_url), '') <> '' then 1
                else 0
              end
            ) + (
              case
                when coalesce(btrim(a.bio), '') <> '' then 1
                else 0
              end
            )
          ) * 100.0 / 8
        )::integer
      from public.alumni a
      where a.user_id = p_user_id
      limit 1
    )
    else 0
  end $function$;

-- ---------- EXECUTE privileges: authenticated only (own-score guard above) ----------
revoke execute on function public.profile_completeness(uuid)
  from public, anon;
grant execute on function public.profile_completeness(uuid)
  to authenticated;
