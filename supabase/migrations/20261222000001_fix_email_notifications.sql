-- ============================================================
-- B-02/B-03: Email notification pipeline fixes
--
-- Problems fixed:
--   1. get_edge_function_url() fell back to the placeholder
--      'https://<your-project-ref>.supabase.co/...' and the
--      app.edge_function_url / app.service_role_key settings were
--      never set live (verified 2026-12-22: both unset), so every
--      DB-triggered email silently failed.
--   2. call_send_email() was EXECUTE-able by ANY authenticated user
--      (grant from 20260831000015), letting regular users trigger
--      privileged email sends.
--   3. email_logs had no status/error columns; send-email also
--      inserted into a non-existent "to" column (actual: to_email)
--      and never logged failures. (email_logs is empty live.)
--
-- Token resolution in call_send_email() (never hardcode secrets):
--   vault secret 'service_role_key'          (create in dashboard)
--   -> vault secret 'interview_reminders_api_key' (legacy fallback)
--   -> app.service_role_key database setting (legacy fallback)
-- The send-email Edge Function accepts ONLY the service-role key,
-- so a wrong fallback value fails closed (401) and is logged.
--
-- Apply with: supabase db push
-- ============================================================

-- ---------- 1. real default Edge Function URL ----------
create or replace function public.get_edge_function_url()
returns text language sql stable security definer set search_path = public as $$
  select coalesce(
    nullif(current_setting('app.edge_function_url', true), ''),
    'https://jbykthdducpsyirztatq.supabase.co/functions/v1/send-email'
  );
$$;

revoke execute on function public.get_edge_function_url()
  from public, authenticated, anon;
grant execute on function public.get_edge_function_url() to service_role;

-- ---------- 2. call_send_email: Vault-backed token, tightened grants ----------
create or replace function public.call_send_email(
  p_type text,
  p_to_email text,
  p_detail text default '',
  p_link text default ''
)
returns void language plpgsql security definer set search_path = public as $function$
declare
  v_url text;
  v_token text;
  v_payload jsonb;
  v_request_id bigint;
begin
  if p_to_email is null or p_to_email = '' then
    return;
  end if;

  v_token :=
    coalesce(
      (select decrypted_secret from vault.decrypted_secrets
        where name = 'service_role_key' limit 1),
      (select decrypted_secret from vault.decrypted_secrets
        where name = 'interview_reminders_api_key' limit 1),
      nullif(current_setting('app.service_role_key', true), '')
    );

  if v_token is null or v_token = '' then
    raise exception 'call_send_email: no service token configured (vault service_role_key)';
  end if;

  v_url := public.get_edge_function_url();
  v_payload := jsonb_build_object(
    'type', p_type,
    'to', p_to_email,
    'data', jsonb_build_object(
      'detail', p_detail,
      'link', p_link
    )
  );

  v_request_id := net.http_post(
    url := v_url,
    body := v_payload,
    params := '{}'::jsonb,
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'apikey', v_token,
      'Authorization', 'Bearer ' || v_token
    ),
    timeout_milliseconds := 5000
  );

  perform net.wake();

exception when others then
  -- Log failure without leaking secrets; never fail the caller's transaction.
  insert into public.audit_logs (action, resource, resource_id, performed_by)
  values ('email_send_failed', 'notifications', null, null);
end;
$function$;

revoke execute on function public.call_send_email(text, text, text, text)
  from public, authenticated, anon;
grant execute on function public.call_send_email(text, text, text, text)
  to service_role;

-- ---------- 3. email_logs: status + error capture ----------
alter table public.email_logs
  add column if not exists status text not null default 'sent',
  add column if not exists error text;

comment on column public.email_logs.status is 'sent | failed (set by send-email Edge Function)';
comment on column public.email_logs.error is 'Provider error message on failure; never contains secrets';
