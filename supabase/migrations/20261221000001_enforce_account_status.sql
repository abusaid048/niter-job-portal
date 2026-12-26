-- ============================================================
-- B-01: Enforce account status (ACTIVE-only) at the RLS layer
--
-- Problem: public.users.status (PENDING default / ACTIVE / SUSPENDED)
-- was never read by any policy. get_user_role() returned the role for
-- every authenticated user, and own-row policies checked raw
-- auth.uid(), so PENDING/SUSPENDED accounts retained full API access.
--
-- Fix:
--   1. current_account_status(): status of the calling user.
--   2. get_user_role() now returns the role ONLY for ACTIVE users
--      (all 95 existing usages are null-safe comparisons).
--   3. my_student_id() / my_company_id() likewise ACTIVE-only.
--   4. SECURITY DEFINER RPCs that bypass RLS (start_conversation,
--      mark_conversation_read, my_conversations) gated in-function;
--      notify_user() suppresses delivery to non-ACTIVE targets.
--   5. Raw-auth.uid() policies recreated with an added
--      current_account_status() = 'ACTIVE' predicate (expressions
--      preserved verbatim from the live policy definitions).
--   6. Guard trigger: an admin cannot suspend their own account or
--      the last ACTIVE admin.
--   7. profile_completeness() is unused by the client (only the
--      definer completeness-guard trigger calls it) -> revoke from
--      authenticated/anon/public.
--
-- Deliberately NOT patched:
--   - "users: read own or admin" SELECT: a non-ACTIVE user must still
--     be able to read their own users row so the frontend can show
--     the pending/suspended screen. The privileged-column trigger
--     (20261013000002) still blocks self-activation/escalation.
--   - "events: public read" / "skills: public read": non-sensitive
--     reference data (USING true). Frontend routes remain gated.
--
-- Backfill: NONE (deliberate). Live counts inspected 2026-12-21:
--   ADMIN ACTIVE x1; STUDENT ACTIVE x3 / PENDING x1 / SUSPENDED x1;
--   ALUMNI PENDING x1; RECRUITER ACTIVE x1; FACULTY ACTIVE x1.
--   The 2 PENDING accounts have no profile row and is_verified=false,
--   so there is no justified auto-approval rule; they stay PENDING
--   until an admin approves them (AdminUsersPage). ACTIVE accounts
--   are unaffected by this migration.
-- Apply with: supabase db push
-- ============================================================

-- ---------- 1. status helper ----------
create or replace function public.current_account_status()
returns public.user_status
language sql stable security definer set search_path = public as $$
  select status from public.users where id = auth.uid()
$$;

-- ---------- 2. role helper: ACTIVE accounts only ----------
create or replace function public.get_user_role()
returns public.user_role
language sql stable security definer set search_path = public as $$
  select case
    when public.current_account_status() = 'ACTIVE'::public.user_status
    then role
  end
  from public.users where id = auth.uid()
$$;

-- ---------- 3. identity helpers: ACTIVE accounts only ----------
create or replace function public.my_student_id()
returns bigint
language sql stable security definer set search_path = public as $$
  select id from public.students
  where user_id = auth.uid()
    and public.current_account_status() = 'ACTIVE'::public.user_status
$$;

create or replace function public.my_company_id()
returns bigint
language sql stable security definer set search_path = public as $$
  select company_id from public.recruiters
  where user_id = auth.uid()
    and public.current_account_status() = 'ACTIVE'::public.user_status
$$;

-- ---------- 4. notify_user: deliver only to ACTIVE targets ----------
create or replace function public.notify_user(p_user_id uuid, p_title text, p_message text)
returns void language plpgsql security definer set search_path = public as $function$
begin
  if not exists (select 1 from public.users where id = p_user_id and status = 'ACTIVE'::public.user_status) then
    return;
  end if;
  insert into public.notifications (user_id, title, message, type)
  values (p_user_id, p_title, p_message, 'notification');
end;
$function$;

create or replace function public.notify_user(p_user_id uuid, p_title text, p_message text, p_type text default 'notification'::text)
returns void language plpgsql security definer set search_path = public as $function$
begin
  if p_user_id is null then
    return;
  end if;
  if not exists (select 1 from public.users where id = p_user_id and status = 'ACTIVE'::public.user_status) then
    return;
  end if;
  insert into public.notifications (user_id, title, message, type)
  values (p_user_id, p_title, p_message, p_type);
end;
$function$;

-- ---------- 5. conversation RPCs (SECURITY DEFINER: bypass RLS) ----------
create or replace function public.start_conversation(p_other_user uuid)
returns bigint language plpgsql security definer set search_path = public as $function$
declare
  v_me uuid := public.user_id_or_null();
  v_conversation_id bigint;
begin
  if v_me is null then
    raise exception 'Not authenticated';
  end if;
  if public.current_account_status() is distinct from 'ACTIVE'::public.user_status then
    raise exception 'Account is not active';
  end if;
  if p_other_user is null or p_other_user = v_me then
    raise exception 'Invalid conversation participant';
  end if;

  select c.id into v_conversation_id
  from public.conversations c
  where (select count(*) from public.conversation_members m
         where m.conversation_id = c.id) = 2
    and exists (select 1 from public.conversation_members m
                where m.conversation_id = c.id and m.user_id = v_me)
    and exists (select 1 from public.conversation_members m
                where m.conversation_id = c.id and m.user_id = p_other_user)
  limit 1;

  if v_conversation_id is null then
    insert into public.conversations (created_by)
    values (v_me)
    returning id into v_conversation_id;

    insert into public.conversation_members (conversation_id, user_id, last_read_at)
    values (v_conversation_id, v_me, now());

    insert into public.conversation_members (conversation_id, user_id, last_read_at)
    values (v_conversation_id, p_other_user, now());
  end if;

  return v_conversation_id;
end;
$function$;

create or replace function public.mark_conversation_read(p_conversation_id bigint)
returns void language plpgsql security definer set search_path = public as $function$
begin
  update public.conversation_members
  set last_read_at = now()
  where conversation_id = p_conversation_id
    and user_id = auth.uid()
    and public.current_account_status() = 'ACTIVE'::public.user_status;
end;
$function$;

create or replace function public.my_conversations()
returns table(conversation_id bigint, other_user_id uuid, other_name text, other_role public.user_role, last_message text, last_message_at timestamp with time zone, unread_count bigint)
language sql stable security definer set search_path = public as $function$
  with mine as (
    select cm.conversation_id, cm.last_read_at
    from public.conversation_members cm
    where cm.user_id = auth.uid()
      and public.current_account_status() = 'ACTIVE'::public.user_status
  ),
  others as (
    select m.conversation_id,
           m.user_id as other_user_id,
           u.name as other_name,
           u.role as other_role
    from mine
    join public.conversation_members m
      on m.conversation_id = mine.conversation_id
     and m.user_id <> auth.uid()
    join public.users u on u.id = m.user_id
  ),
  lastmsg as (
    select distinct on (conversation_id)
           conversation_id,
           body as last_message,
           created_at as last_message_at
    from public.messages
    order by conversation_id, created_at desc
  )
  select o.conversation_id,
         o.other_user_id,
         o.other_name,
         o.other_role,
         lm.last_message,
         lm.last_message_at,
         (select count(*)::bigint
          from public.messages me
          where me.conversation_id = o.conversation_id
            and me.sender_id <> auth.uid()
            and (mine.last_read_at IS NULL OR me.created_at > mine.last_read_at)
         ) as unread_count
  from others o
  left join lastmsg lm on lm.conversation_id = o.conversation_id
  left join mine on mine.conversation_id = o.conversation_id
  order by lm.last_message_at desc nulls last;
$function$;

-- ---------- 6. self-suspend / last-admin guard ----------
create or replace function public.guard_admin_suspension()
returns trigger language plpgsql security definer set search_path = public as $function$
begin
  if new.status = 'SUSPENDED' and old.status is distinct from 'SUSPENDED' then
    if auth.uid() is not null and new.id = auth.uid() then
      raise exception 'You cannot suspend your own account.';
    end if;
    if new.role = 'ADMIN' then
      if (select count(*) from public.users
          where role = 'ADMIN' and status = 'ACTIVE') <= 1 then
        raise exception 'Cannot suspend the last active admin.';
      end if;
    end if;
  end if;
  return new;
end;
$function$;

drop trigger if exists trg_users_guard_admin_suspension on public.users;
create trigger trg_users_guard_admin_suspension
  before update of status on public.users
  for each row execute function public.guard_admin_suspension();

-- ---------- 7. profile_completeness: definer-trigger use only ----------
revoke execute on function public.profile_completeness(uuid)
  from public, authenticated, anon;
grant execute on function public.profile_completeness(uuid) to service_role;

-- ---------- 8. raw-auth.uid() policies: add ACTIVE predicate ----------
-- Expressions preserved verbatim from live pg_policies definitions;
-- each recreated policy ANDs current_account_status() = 'ACTIVE'.

-- public.alumni: alumni: manage own row
drop policy if exists "alumni: manage own row" on public.alumni;
create policy "alumni: manage own row" on public.alumni for all  using (((user_id = auth.uid())) and (public.current_account_status() = 'ACTIVE'::public.user_status))  with check (((user_id = auth.uid())) and (public.current_account_status() = 'ACTIVE'::public.user_status));

-- public.alumni: alumni: read applicants for job poster
drop policy if exists "alumni: read applicants for job poster" on public.alumni;
create policy "alumni: read applicants for job poster" on public.alumni for select  using (((user_id IN ( SELECT a.applicant_user_id
   FROM applications a
  WHERE (a.job_id IN ( SELECT j.id
           FROM jobs j
          WHERE (j.posted_by = auth.uid())))))) and (public.current_account_status() = 'ACTIVE'::public.user_status));

-- public.alumni: alumni: read own or admin
drop policy if exists "alumni: read own or admin" on public.alumni;
create policy "alumni: read own or admin" on public.alumni for select  using ((((user_id = auth.uid()) OR (get_user_role() = 'ADMIN'::user_role))) and (public.current_account_status() = 'ACTIVE'::public.user_status));

-- public.alumni_cvs: alumni_cvs: own or admin
drop policy if exists "alumni_cvs: own or admin" on public.alumni_cvs;
create policy "alumni_cvs: own or admin" on public.alumni_cvs for all  using ((((alumni_id IN ( SELECT alumni.id
   FROM alumni
  WHERE (alumni.user_id = auth.uid()))) OR (get_user_role() = 'ADMIN'::user_role))) and (public.current_account_status() = 'ACTIVE'::public.user_status))  with check ((((alumni_id IN ( SELECT alumni.id
   FROM alumni
  WHERE (alumni.user_id = auth.uid()))) OR (get_user_role() = 'ADMIN'::user_role))) and (public.current_account_status() = 'ACTIVE'::public.user_status));

-- public.alumni_education: alumni_education: own or admin
drop policy if exists "alumni_education: own or admin" on public.alumni_education;
create policy "alumni_education: own or admin" on public.alumni_education for all  using ((((alumni_id IN ( SELECT alumni.id
   FROM alumni
  WHERE (alumni.user_id = auth.uid()))) OR (get_user_role() = 'ADMIN'::user_role))) and (public.current_account_status() = 'ACTIVE'::public.user_status))  with check ((((alumni_id IN ( SELECT alumni.id
   FROM alumni
  WHERE (alumni.user_id = auth.uid()))) OR (get_user_role() = 'ADMIN'::user_role))) and (public.current_account_status() = 'ACTIVE'::public.user_status));

-- public.alumni_experience: alumni_experience: own or admin
drop policy if exists "alumni_experience: own or admin" on public.alumni_experience;
create policy "alumni_experience: own or admin" on public.alumni_experience for all  using ((((alumni_id IN ( SELECT alumni.id
   FROM alumni
  WHERE (alumni.user_id = auth.uid()))) OR (get_user_role() = 'ADMIN'::user_role))) and (public.current_account_status() = 'ACTIVE'::public.user_status))  with check ((((alumni_id IN ( SELECT alumni.id
   FROM alumni
  WHERE (alumni.user_id = auth.uid()))) OR (get_user_role() = 'ADMIN'::user_role))) and (public.current_account_status() = 'ACTIVE'::public.user_status));

-- public.alumni_projects: alumni_projects: own or admin
drop policy if exists "alumni_projects: own or admin" on public.alumni_projects;
create policy "alumni_projects: own or admin" on public.alumni_projects for all  using ((((alumni_id IN ( SELECT alumni.id
   FROM alumni
  WHERE (alumni.user_id = auth.uid()))) OR (get_user_role() = 'ADMIN'::user_role))) and (public.current_account_status() = 'ACTIVE'::public.user_status))  with check ((((alumni_id IN ( SELECT alumni.id
   FROM alumni
  WHERE (alumni.user_id = auth.uid()))) OR (get_user_role() = 'ADMIN'::user_role))) and (public.current_account_status() = 'ACTIVE'::public.user_status));

-- public.alumni_skills: alumni_skills: own or admin
drop policy if exists "alumni_skills: own or admin" on public.alumni_skills;
create policy "alumni_skills: own or admin" on public.alumni_skills for all  using ((((alumni_id IN ( SELECT alumni.id
   FROM alumni
  WHERE (alumni.user_id = auth.uid()))) OR (get_user_role() = 'ADMIN'::user_role))) and (public.current_account_status() = 'ACTIVE'::public.user_status))  with check ((((alumni_id IN ( SELECT alumni.id
   FROM alumni
  WHERE (alumni.user_id = auth.uid()))) OR (get_user_role() = 'ADMIN'::user_role))) and (public.current_account_status() = 'ACTIVE'::public.user_status));

-- public.applications: applications: read owner / recruiter / admin
drop policy if exists "applications: read owner / recruiter / admin" on public.applications;
create policy "applications: read owner / recruiter / admin" on public.applications for select  using ((((student_id = my_student_id()) OR (applicant_user_id = auth.uid()) OR (job_id IN ( SELECT j.id
   FROM jobs j
  WHERE (j.company_id = my_company_id()))) OR (job_id IN ( SELECT j.id
   FROM jobs j
  WHERE (j.posted_by = auth.uid()))) OR (get_user_role() = 'ADMIN'::user_role))) and (public.current_account_status() = 'ACTIVE'::public.user_status));

-- public.applications: applications: recruiter / student / admin update
drop policy if exists "applications: recruiter / student / admin update" on public.applications;
create policy "applications: recruiter / student / admin update" on public.applications for update  using ((((student_id = my_student_id()) OR (applicant_user_id = auth.uid()) OR (job_id IN ( SELECT j.id
   FROM jobs j
  WHERE (j.company_id = my_company_id()))) OR (job_id IN ( SELECT j.id
   FROM jobs j
  WHERE (j.posted_by = auth.uid()))) OR (get_user_role() = 'ADMIN'::user_role))) and (public.current_account_status() = 'ACTIVE'::public.user_status))  with check ((((student_id = my_student_id()) OR (applicant_user_id = auth.uid()) OR (job_id IN ( SELECT j.id
   FROM jobs j
  WHERE (j.company_id = my_company_id()))) OR (job_id IN ( SELECT j.id
   FROM jobs j
  WHERE (j.posted_by = auth.uid()))) OR (get_user_role() = 'ADMIN'::user_role))) and (public.current_account_status() = 'ACTIVE'::public.user_status));

-- public.companies: companies: authenticated create
drop policy if exists "companies: authenticated create" on public.companies;
create policy "companies: authenticated create" on public.companies for insert  with check (((auth.role() = 'authenticated'::text)) and (public.current_account_status() = 'ACTIVE'::public.user_status));

-- public.companies: companies: read verified / owner / admin
drop policy if exists "companies: read verified / owner / admin" on public.companies;
create policy "companies: read verified / owner / admin" on public.companies for select  using ((((verification_status = 'VERIFIED'::company_verification) OR (created_by = auth.uid()) OR (get_user_role() = 'ADMIN'::user_role))) and (public.current_account_status() = 'ACTIVE'::public.user_status));

-- public.companies: companies: update owner or admin
drop policy if exists "companies: update owner or admin" on public.companies;
create policy "companies: update owner or admin" on public.companies for update  using ((((created_by = auth.uid()) OR (get_user_role() = 'ADMIN'::user_role))) and (public.current_account_status() = 'ACTIVE'::public.user_status));

-- public.conversation_members: members: read own / admin
drop policy if exists "members: read own / admin" on public.conversation_members;
create policy "members: read own / admin" on public.conversation_members for select  using ((((user_id = auth.uid()) OR (get_user_role() = 'ADMIN'::user_role))) and (public.current_account_status() = 'ACTIVE'::public.user_status));

-- public.conversation_members: members: update own last_read_at
drop policy if exists "members: update own last_read_at" on public.conversation_members;
create policy "members: update own last_read_at" on public.conversation_members for update  using (((user_id = auth.uid())) and (public.current_account_status() = 'ACTIVE'::public.user_status))  with check (((user_id = auth.uid())) and (public.current_account_status() = 'ACTIVE'::public.user_status));

-- public.conversations: conversations: any authenticated can create
drop policy if exists "conversations: any authenticated can create" on public.conversations;
create policy "conversations: any authenticated can create" on public.conversations for insert  with check (((auth.role() = 'authenticated'::text)) and (public.current_account_status() = 'ACTIVE'::public.user_status));

-- public.conversations: conversations: read member or admin
drop policy if exists "conversations: read member or admin" on public.conversations;
create policy "conversations: read member or admin" on public.conversations for select  using ((((id IN ( SELECT conversation_members.conversation_id
   FROM conversation_members
  WHERE (conversation_members.user_id = auth.uid()))) OR (get_user_role() = 'ADMIN'::user_role))) and (public.current_account_status() = 'ACTIVE'::public.user_status));

-- public.cvs: cvs: read applicants for job poster
drop policy if exists "cvs: read applicants for job poster" on public.cvs;
create policy "cvs: read applicants for job poster" on public.cvs for select  using (((id IN ( SELECT a.cv_id
   FROM applications a
  WHERE (a.job_id IN ( SELECT j.id
           FROM jobs j
          WHERE (j.posted_by = auth.uid())))))) and (public.current_account_status() = 'ACTIVE'::public.user_status));

-- public.education: education: read applicants for job poster
drop policy if exists "education: read applicants for job poster" on public.education;
create policy "education: read applicants for job poster" on public.education for select  using (((student_id IN ( SELECT a.student_id
   FROM applications a
  WHERE (a.job_id IN ( SELECT j.id
           FROM jobs j
          WHERE (j.posted_by = auth.uid())))))) and (public.current_account_status() = 'ACTIVE'::public.user_status));

-- public.experience: experience: read applicants for job poster
drop policy if exists "experience: read applicants for job poster" on public.experience;
create policy "experience: read applicants for job poster" on public.experience for select  using (((student_id IN ( SELECT a.student_id
   FROM applications a
  WHERE (a.job_id IN ( SELECT j.id
           FROM jobs j
          WHERE (j.posted_by = auth.uid())))))) and (public.current_account_status() = 'ACTIVE'::public.user_status));

-- public.faculty: faculty: read own or admin
drop policy if exists "faculty: read own or admin" on public.faculty;
create policy "faculty: read own or admin" on public.faculty for select  using ((((user_id = auth.uid()) OR (get_user_role() = 'ADMIN'::user_role))) and (public.current_account_status() = 'ACTIVE'::public.user_status));

-- public.interviews: interviews: manage recruiter / admin
drop policy if exists "interviews: manage recruiter / admin" on public.interviews;
create policy "interviews: manage recruiter / admin" on public.interviews for all  using ((((scheduled_by = auth.uid()) OR (application_id IN ( SELECT applications.id
   FROM applications
  WHERE (applications.job_id IN ( SELECT jobs.id
           FROM jobs
          WHERE (jobs.company_id = my_company_id()))))) OR (get_user_role() = ANY (ARRAY['ADMIN'::user_role, 'FACULTY'::user_role])))) and (public.current_account_status() = 'ACTIVE'::public.user_status))  with check (((get_user_role() = ANY (ARRAY['ADMIN'::user_role, 'RECRUITER'::user_role, 'FACULTY'::user_role]))) and (public.current_account_status() = 'ACTIVE'::public.user_status));

-- public.interviews: interviews: read applicant / recruiter / admin
drop policy if exists "interviews: read applicant / recruiter / admin" on public.interviews;
create policy "interviews: read applicant / recruiter / admin" on public.interviews for select  using ((((application_id IN ( SELECT applications.id
   FROM applications
  WHERE (applications.student_id = my_student_id()))) OR (application_id IN ( SELECT applications.id
   FROM applications
  WHERE (applications.job_id IN ( SELECT jobs.id
           FROM jobs
          WHERE (jobs.company_id = my_company_id()))))) OR (get_user_role() = 'ADMIN'::user_role))) and (public.current_account_status() = 'ACTIVE'::public.user_status));

-- public.job_reports: reports: any authenticated user
drop policy if exists "reports: any authenticated user" on public.job_reports;
create policy "reports: any authenticated user" on public.job_reports for insert  with check (((auth.role() = 'authenticated'::text)) and (public.current_account_status() = 'ACTIVE'::public.user_status));

-- public.job_reports: reports: read reporter / admin
drop policy if exists "reports: read reporter / admin" on public.job_reports;
create policy "reports: read reporter / admin" on public.job_reports for select  using ((((reporter_id = auth.uid()) OR (get_user_role() = 'ADMIN'::user_role))) and (public.current_account_status() = 'ACTIVE'::public.user_status));

-- public.jobs: jobs: delete own closed
drop policy if exists "jobs: delete own closed" on public.jobs;
create policy "jobs: delete own closed" on public.jobs for delete  using ((((posted_by = auth.uid()) AND (status = 'CLOSED'::job_status))) and (public.current_account_status() = 'ACTIVE'::public.user_status));

-- public.jobs: jobs: read published / owner / admin
drop policy if exists "jobs: read published / owner / admin" on public.jobs;
create policy "jobs: read published / owner / admin" on public.jobs for select  using ((((status = 'PUBLISHED'::job_status) OR (posted_by = auth.uid()) OR (get_user_role() = 'ADMIN'::user_role))) and (public.current_account_status() = 'ACTIVE'::public.user_status));

-- public.jobs: jobs: update owner / admin
drop policy if exists "jobs: update owner / admin" on public.jobs;
create policy "jobs: update owner / admin" on public.jobs for update  using ((((posted_by = auth.uid()) OR (get_user_role() = 'ADMIN'::user_role))) and (public.current_account_status() = 'ACTIVE'::public.user_status));

-- public.messages: messages: delete own message
drop policy if exists "messages: delete own message" on public.messages;
create policy "messages: delete own message" on public.messages for delete  using (((sender_id = auth.uid())) and (public.current_account_status() = 'ACTIVE'::public.user_status));

-- public.messages: messages: mark read as participant
drop policy if exists "messages: mark read as participant" on public.messages;
create policy "messages: mark read as participant" on public.messages for update  using (((conversation_id IN ( SELECT conversation_members.conversation_id
   FROM conversation_members
  WHERE (conversation_members.user_id = auth.uid())))) and (public.current_account_status() = 'ACTIVE'::public.user_status));

-- public.messages: messages: read participants / admin
drop policy if exists "messages: read participants / admin" on public.messages;
create policy "messages: read participants / admin" on public.messages for select  using ((((sender_id = auth.uid()) OR (conversation_id IN ( SELECT conversation_members.conversation_id
   FROM conversation_members
  WHERE (conversation_members.user_id = auth.uid()))) OR (get_user_role() = 'ADMIN'::user_role))) and (public.current_account_status() = 'ACTIVE'::public.user_status));

-- public.messages: messages: send as participant
drop policy if exists "messages: send as participant" on public.messages;
create policy "messages: send as participant" on public.messages for insert  with check ((((sender_id = auth.uid()) AND (conversation_id IN ( SELECT conversation_members.conversation_id
   FROM conversation_members
  WHERE (conversation_members.user_id = auth.uid()))))) and (public.current_account_status() = 'ACTIVE'::public.user_status));

-- public.notifications: notifications: delete own
drop policy if exists "notifications: delete own" on public.notifications;
create policy "notifications: delete own" on public.notifications for delete  using (((user_id = auth.uid())) and (public.current_account_status() = 'ACTIVE'::public.user_status));

-- public.notifications: notifications: mark read
drop policy if exists "notifications: mark read" on public.notifications;
create policy "notifications: mark read" on public.notifications for update  using ((((user_id = auth.uid()) OR (get_user_role() = 'ADMIN'::user_role))) and (public.current_account_status() = 'ACTIVE'::public.user_status));

-- public.notifications: notifications: read own / admin
drop policy if exists "notifications: read own / admin" on public.notifications;
create policy "notifications: read own / admin" on public.notifications for select  using ((((user_id = auth.uid()) OR (get_user_role() = 'ADMIN'::user_role))) and (public.current_account_status() = 'ACTIVE'::public.user_status));

-- public.projects: projects: read applicants for job poster
drop policy if exists "projects: read applicants for job poster" on public.projects;
create policy "projects: read applicants for job poster" on public.projects for select  using (((student_id IN ( SELECT a.student_id
   FROM applications a
  WHERE (a.job_id IN ( SELECT j.id
           FROM jobs j
          WHERE (j.posted_by = auth.uid())))))) and (public.current_account_status() = 'ACTIVE'::public.user_status));

-- public.recommendations: recommendations: read student / faculty / admin
drop policy if exists "recommendations: read student / faculty / admin" on public.recommendations;
create policy "recommendations: read student / faculty / admin" on public.recommendations for select  using ((((student_id = my_student_id()) OR (faculty_id = auth.uid()) OR (get_user_role() = 'ADMIN'::user_role))) and (public.current_account_status() = 'ACTIVE'::public.user_status));

-- public.recruiters: recruiters: manage own row
drop policy if exists "recruiters: manage own row" on public.recruiters;
create policy "recruiters: manage own row" on public.recruiters for all  using (((user_id = auth.uid())) and (public.current_account_status() = 'ACTIVE'::public.user_status))  with check (((user_id = auth.uid())) and (public.current_account_status() = 'ACTIVE'::public.user_status));

-- public.recruiters: recruiters: read own or admin
drop policy if exists "recruiters: read own or admin" on public.recruiters;
create policy "recruiters: read own or admin" on public.recruiters for select  using ((((user_id = auth.uid()) OR (get_user_role() = 'ADMIN'::user_role))) and (public.current_account_status() = 'ACTIVE'::public.user_status));

-- public.referrals: referrals: read alumni / student / admin
drop policy if exists "referrals: read alumni / student / admin" on public.referrals;
create policy "referrals: read alumni / student / admin" on public.referrals for select  using ((((alumni_id = auth.uid()) OR (student_id = my_student_id()) OR (get_user_role() = 'ADMIN'::user_role))) and (public.current_account_status() = 'ACTIVE'::public.user_status));

-- public.students: students: manage own row
drop policy if exists "students: manage own row" on public.students;
create policy "students: manage own row" on public.students for all  using (((user_id = auth.uid())) and (public.current_account_status() = 'ACTIVE'::public.user_status))  with check (((user_id = auth.uid())) and (public.current_account_status() = 'ACTIVE'::public.user_status));

-- public.students: students: read applicants for job poster
drop policy if exists "students: read applicants for job poster" on public.students;
create policy "students: read applicants for job poster" on public.students for select  using (((id IN ( SELECT a.student_id
   FROM applications a
  WHERE (a.job_id IN ( SELECT j.id
           FROM jobs j
          WHERE (j.posted_by = auth.uid())))))) and (public.current_account_status() = 'ACTIVE'::public.user_status));

-- public.students: students: read own / faculty / admin
drop policy if exists "students: read own / faculty / admin" on public.students;
create policy "students: read own / faculty / admin" on public.students for select  using ((((user_id = auth.uid()) OR (get_user_role() = ANY (ARRAY['FACULTY'::user_role, 'ADMIN'::user_role])))) and (public.current_account_status() = 'ACTIVE'::public.user_status));

-- public.student_skills: student_skills: read applicants for job poster
drop policy if exists "student_skills: read applicants for job poster" on public.student_skills;
create policy "student_skills: read applicants for job poster" on public.student_skills for select  using (((student_id IN ( SELECT a.student_id
   FROM applications a
  WHERE (a.job_id IN ( SELECT j.id
           FROM jobs j
          WHERE (j.posted_by = auth.uid())))))) and (public.current_account_status() = 'ACTIVE'::public.user_status));

-- public.users: users: read alumni applicants for job poster
drop policy if exists "users: read alumni applicants for job poster" on public.users;
create policy "users: read alumni applicants for job poster" on public.users for select  using (((id IN ( SELECT a.applicant_user_id
   FROM applications a
  WHERE (a.job_id IN ( SELECT j.id
           FROM jobs j
          WHERE (j.posted_by = auth.uid())))))) and (public.current_account_status() = 'ACTIVE'::public.user_status));

-- public.users: users: read applicants for job poster
drop policy if exists "users: read applicants for job poster" on public.users;
create policy "users: read applicants for job poster" on public.users for select  using (((id IN ( SELECT s.user_id
   FROM (students s
     JOIN applications a ON ((a.student_id = s.id)))
  WHERE (a.job_id IN ( SELECT j.id
           FROM jobs j
          WHERE (j.posted_by = auth.uid())))))) and (public.current_account_status() = 'ACTIVE'::public.user_status));

-- public.users: users: update own or admin
drop policy if exists "users: update own or admin" on public.users;
create policy "users: update own or admin" on public.users for update  using ((((id = auth.uid()) OR (get_user_role() = 'ADMIN'::user_role))) and (public.current_account_status() = 'ACTIVE'::public.user_status));

-- storage.objects: uploads: delete own objects
drop policy if exists "uploads: delete own objects" on storage.objects;
create policy "uploads: delete own objects" on storage.objects for delete  using ((((bucket_id = 'uploads'::text) AND (owner = auth.uid()))) and (public.current_account_status() = 'ACTIVE'::public.user_status));

-- storage.objects: uploads: read applicant cvs for job poster
drop policy if exists "uploads: read applicant cvs for job poster" on storage.objects;
create policy "uploads: read applicant cvs for job poster" on storage.objects for select  using ((((bucket_id = 'uploads'::text) AND (name ~~ 'cvs/%'::text) AND (owner IN ( SELECT s.user_id
   FROM ((applications a
     JOIN jobs j ON ((j.id = a.job_id)))
     JOIN students s ON ((s.id = a.student_id)))
  WHERE (j.posted_by = auth.uid()))))) and (public.current_account_status() = 'ACTIVE'::public.user_status));

-- storage.objects: uploads: read own objects
drop policy if exists "uploads: read own objects" on storage.objects;
create policy "uploads: read own objects" on storage.objects for select  using ((((bucket_id = 'uploads'::text) AND (owner = auth.uid()))) and (public.current_account_status() = 'ACTIVE'::public.user_status));

-- storage.objects: uploads: update own objects
drop policy if exists "uploads: update own objects" on storage.objects;
create policy "uploads: update own objects" on storage.objects for update  using ((((bucket_id = 'uploads'::text) AND (owner = auth.uid()))) and (public.current_account_status() = 'ACTIVE'::public.user_status));

-- storage.objects: uploads: upload own objects
drop policy if exists "uploads: upload own objects" on storage.objects;
create policy "uploads: upload own objects" on storage.objects for insert  with check ((((bucket_id = 'uploads'::text) AND (owner = auth.uid()))) and (public.current_account_status() = 'ACTIVE'::public.user_status));
