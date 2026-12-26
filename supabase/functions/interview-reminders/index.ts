// Edge Function: interview-reminders
// Scheduled task: notifies applicants about interviews starting within the
// next 24 hours. Invoked hourly by pg_cron (net.http_post).
//
// Authorization (B-03): verify_jwt is disabled in config.toml because the
// cron caller authenticates with a shared secret header instead of a JWT.
// Accepts (constant-time compared) any of:
//   - header "x-cron-secret" == CRON_SECRET env
//   - header "apikey"        == CRON_SECRET env   (current cron sends this:
//                                                  vault 'interview_reminders_api_key')
//   - Authorization: Bearer  == CRON_SECRET env or SUPABASE_SERVICE_ROLE_KEY
// Operator setup: supabase secrets set CRON_SECRET=<value of vault
// 'interview_reminders_api_key'>. Until set, requests fail closed (401)
// unless they carry the service-role key.

import { createClient } from "npm:@supabase/supabase-js@2";
const supabase = createClient(
  Deno.env.get("SUPABASE_URL") ?? "",
  Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "",
);

function safeEqual(a: string, b: string): boolean {
  const enc = new TextEncoder();
  const ab = enc.encode(a);
  const bb = enc.encode(b);
  let diff = ab.length ^ bb.length;
  const len = Math.max(ab.length, bb.length);
  for (let i = 0; i < len; i++) {
    diff |= (ab[i] ?? 0) ^ (bb[i] ?? 0);
  }
  return diff === 0;
}

function isAuthorized(req: Request): boolean {
  const cronSecret = Deno.env.get("CRON_SECRET") ?? "";
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
  const expected = [cronSecret, serviceKey].filter(Boolean);
  if (expected.length === 0) return false;

  const auth = req.headers.get("authorization") ?? "";
  const bearer = auth.startsWith("Bearer ") ? auth.slice(7) : "";
  const candidates = [
    req.headers.get("x-cron-secret") ?? "",
    req.headers.get("apikey") ?? "",
    bearer,
  ].filter(Boolean);

  return candidates.some((c) => expected.some((e) => safeEqual(c, e)));
}

Deno.serve(async (req) => {
  if (req.method !== "POST") {
    return Response.json({ error: "method not allowed" }, { status: 405 });
  }
  if (!isAuthorized(req)) {
    return Response.json({ error: "unauthorized" }, { status: 401 });
  }
  const from = new Date();
  const to = new Date(from.getTime() + 24 * 60 * 60 * 1000);

  const { data: interviews, error } = await supabase
    .from("interviews")
    .select(
      `
      id,
      interview_date,
      start_time,
      meeting_link,
      application_id,
      applications(students(user_id), applicant_user_id)
    `,
    )
    .eq("status", "SCHEDULED")
    .gte("interview_date", from.toISOString().slice(0, 10))
    .lte("interview_date", to.toISOString().slice(0, 10));

  if (error) {
    return Response.json({ error: error.message }, { status: 500 });
  }

  let notified = 0;
  for (const interview of interviews ?? []) {
    const user_id =
      interview.applications?.students?.user_id ??
      interview.applications?.applicant_user_id;
    if (!user_id) continue;

    // B-01 consistency: never notify non-ACTIVE accounts.
    const { data: target } = await supabase
      .from("users")
      .select("status")
      .eq("id", user_id)
      .maybeSingle();
    if (target?.status !== "ACTIVE") continue;

    const { data: existing } = await supabase
      .from("interview_reminders")
      .select("id")
      .eq("interview_id", interview.id)
      .limit(1);

    if ((existing ?? []).length > 0) continue;

    const { error: ins } = await supabase.from("interview_reminders").insert({
      interview_id: interview.id,
    });
    if (ins) continue;

    await supabase.from("notifications").insert({
      user_id,
      title: "Upcoming interview reminder",
      message:
        `Your interview is on ${interview.interview_date} at ${interview.start_time}.` +
        (interview.meeting_link ? ` Join: ${interview.meeting_link}` : ""),
      type: "interview_reminder",
    });
    notified++;
  }

  return Response.json({ ok: true, notified, window: { from, to } });
});
