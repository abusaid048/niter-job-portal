-- ============================================================
-- B-04: Create a placement record when an application is SELECTED
--
-- Problem: applications could transition to SELECTED, but the
-- placements table was never written to (zero INSERTs anywhere),
-- so faculty/admin placement analytics and reports were empty.
--
-- Mechanism: AFTER INSERT OR UPDATE OF status trigger on
-- applications, SECURITY DEFINER:
--   * status becomes SELECTED  -> insert exactly one placement
--     (partial unique index + ON CONFLICT DO NOTHING make repeats
--     and manual admin inserts idempotent);
--   * status leaves SELECTED   -> delete that application's
--     placement (keeps the invariant "placement exists iff the
--     application is currently SELECTED" for analytics).
-- The definer trigger bypasses RLS, so recruiters/admins performing
-- the status change need (and get) NO direct placements write
-- policy: non-admins still cannot insert/update/delete placements
-- directly. Existing policies are preserved:
--   placements: admin only (ALL) / read admin-faculty-recruiter.
--
-- Schema adjustments for alumni applicants: applications.student_id
-- is nullable for alumni (applicant_user_id instead), while
-- placements.student_id was NOT NULL. student_id is now nullable
-- and applicant_user_id (nullable FK) records alumni selections;
-- a CHECK guarantees at least one candidate is present. Reports
-- already null-handle placements.students (?? 'Other' / job dept).
--
-- Backfill: inserts placements for applications already SELECTED
-- at apply time (none live on 2026-12-23), ON CONFLICT DO NOTHING.
-- offer_date = date of selection; salary stays NULL (negotiated
-- offers are not derivable from jobs.salary_min/max - do not guess).
-- Apply with: supabase db push
-- ============================================================

-- ---------- 1. schema: alumni candidates ----------
alter table public.placements
  alter column student_id drop not null;

alter table public.placements
  add column if not exists applicant_user_id uuid
    references public.users (id) on delete set null;

do $$
begin
  if not exists (
    select 1 from pg_constraint where conname = 'chk_placements_candidate'
  ) then
    alter table public.placements
      add constraint chk_placements_candidate
      check (student_id is not null or applicant_user_id is not null);
  end if;
end $$;

create unique index if not exists uq_placements_application
  on public.placements (application_id)
  where application_id is not null;

-- ---------- 2. placement sync trigger ----------
create or replace function public.sync_placement_on_status()
returns trigger language plpgsql security definer set search_path = public as $function$
begin
  if tg_op = 'INSERT' then
    if new.status = 'SELECTED' then
      insert into public.placements (
        application_id, student_id, applicant_user_id, job_id, company_id, offer_date
      )
      values (
        new.id,
        new.student_id,
        new.applicant_user_id,
        new.job_id,
        (select company_id from public.jobs where id = new.job_id),
        current_date
      )
      on conflict (application_id) where application_id is not null do nothing;
    end if;
    return new;
  end if;

  -- UPDATE path
  if new.status = 'SELECTED' and old.status is distinct from 'SELECTED' then
    insert into public.placements (
      application_id, student_id, applicant_user_id, job_id, company_id, offer_date
    )
    values (
      new.id,
      new.student_id,
      new.applicant_user_id,
      new.job_id,
      (select company_id from public.jobs where id = new.job_id),
      current_date
    )
    on conflict (application_id) where application_id is not null do nothing;
  elsif new.status is distinct from 'SELECTED' and old.status = 'SELECTED' then
    delete from public.placements where application_id = new.id;
  end if;

  return new;
end;
$function$;

drop trigger if exists trg_applications_sync_placement on public.applications;
create trigger trg_applications_sync_placement
  after insert or update of status on public.applications
  for each row execute function public.sync_placement_on_status();

-- ---------- 3. backfill existing SELECTED applications ----------
insert into public.placements (
  application_id, student_id, applicant_user_id, job_id, company_id, offer_date
)
select
  a.id,
  a.student_id,
  a.applicant_user_id,
  a.job_id,
  j.company_id,
  current_date
from public.applications a
join public.jobs j on j.id = a.job_id
where a.status = 'SELECTED'
on conflict (application_id) where application_id is not null do nothing;
