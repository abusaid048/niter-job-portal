// Edge Function: send-email
// Sends transactional email through Resend.
//
// Authorization (B-03): ONLY the Supabase service-role key is accepted
// (Authorization: Bearer <SUPABASE_SERVICE_ROLE_KEY>). Callers are the
// database triggers via call_send_email() (pg_net) — never the browser.
// The previous anonymous/authenticated invocation path was removed:
// arbitrary users could send mail to arbitrary recipients.
//
// Configuration:
//   RESEND_API_KEY            (required secret)
//   EMAIL_FROM                (required for real delivery, e.g.
//                              "NITER Job Portal <no-reply@your-domain>")
//                              Falls back to onboarding@resend.dev with a
//                              warning log — Resend's test domain delivers
//                              ONLY to the account owner's address, so
//                              production delivery requires a verified
//                              domain + EMAIL_FROM (B-02, operator step).
//   SUPABASE_URL / SUPABASE_SERVICE_ROLE_KEY (auto-provided)

import { Resend } from "npm:resend";
import { createClient } from "npm:@supabase/supabase-js@2";

const resend = new Resend(Deno.env.get("RESEND_API_KEY") ?? "");
const supabase = createClient(
  Deno.env.get("SUPABASE_URL") ?? "",
  Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "",
);

const EMAIL_FROM = Deno.env.get("EMAIL_FROM") ??
  "NITER Job Portal <onboarding@resend.dev>";

const TEMPLATES: Record<string, { subject: string; text: string }> = {
  verification: {
    subject: "Verify your NITER Job Portal email",
    text: "Click the link below to verify your email.",
  },
  password_reset: {
    subject: "Reset your NITER Job Portal password",
    text: "Click the link below to reset your password.",
  },
  interview_scheduled: {
    subject: "Interview scheduled",
    text: "Your interview has been scheduled. See details below.",
  },
  interview_reminder: {
    subject: "Upcoming interview reminder",
    text: "Reminder: you have an interview coming up.",
  },
  status_change: {
    subject: "Application status update",
    text: "Your application status has changed.",
  },
  job_approval: {
    subject: "Your job post was approved",
    text: "Your job post has been approved.",
  },
  // Added for B-02: types emitted by DB triggers in
  // 20260831000015_email_notifications.sql, previously rejected (400).
  application_submitted: {
    subject: "New application received",
    text: "A candidate has applied to one of your job posts.",
  },
  referral_received: {
    subject: "You received a referral",
    text: "An alumnus has referred you for a role. See details below.",
  },
  recommendation_received: {
    subject: "You received a recommendation",
    text: "A faculty member has recommended you. See details below.",
  },
};

// Constant-time string comparison (no early exit on mismatch position).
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
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
  if (!serviceKey) return false;
  const auth = req.headers.get("authorization") ?? "";
  const bearer = auth.startsWith("Bearer ") ? auth.slice(7) : "";
  return bearer.length > 0 && safeEqual(bearer, serviceKey);
}

async function logEmail(
  type: string,
  to: string,
  status: "sent" | "failed",
  emailId?: string | null,
  error?: string | null,
) {
  const { error: insErr } = await supabase.from("email_logs").insert({
    type,
    to_email: to,
    email_id: emailId ?? null,
    status,
    error: error ? error.slice(0, 500) : null,
  });
  if (insErr) {
    console.error("[send-email] email_logs insert failed:", insErr.message);
  }
}

Deno.serve(async (req) => {
  if (req.method !== "POST") {
    return Response.json({ error: "method not allowed" }, { status: 405 });
  }

  if (!isAuthorized(req)) {
    return Response.json({ error: "unauthorized" }, { status: 401 });
  }

  let type: unknown, to: unknown, data: { link?: unknown; detail?: unknown } = {};
  try {
    ({ type, to, data } = await req.json());
  } catch {
    return Response.json({ error: "invalid JSON body" }, { status: 400 });
  }

  if (typeof type !== "string" || typeof to !== "string" || !type || !to) {
    return Response.json({ error: "type and to are required" }, { status: 400 });
  }

  const tpl = TEMPLATES[type];
  if (!tpl) {
    return Response.json({ error: `unknown email type: ${type}` }, { status: 400 });
  }

  // Recipient comes from trusted DB records (trigger callers). Validate
  // shape anyway; never reflect unvalidated input into headers.
  if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(to) || to.length > 254) {
    return Response.json({ error: "invalid recipient" }, { status: 400 });
  }

  const link = typeof data?.link === "string" ? data.link.slice(0, 500) : "";
  if (link && !/^https:\/\//i.test(link)) {
    return Response.json({ error: "link must be https" }, { status: 400 });
  }
  const detail = typeof data?.detail === "string" ? data.detail.slice(0, 2000) : "";

  if (EMAIL_FROM.includes("onboarding@resend.dev")) {
    console.warn(
      "[send-email] EMAIL_FROM not set: using Resend test domain " +
        "(delivers only to the Resend account owner). Set EMAIL_FROM " +
        "to a verified-domain sender for real delivery.",
    );
  }

  const { data: email, error } = await resend.emails.send({
    from: EMAIL_FROM,
    to,
    subject: tpl.subject,
    text: `${tpl.text}\n\n${link}\n${detail}`.trim(),
  });

  if (error) {
    console.error("[send-email] Resend send failed:", error.message);
    await logEmail(type, to, "failed", null, error.message);
    return Response.json({ error: "send failed" }, { status: 500 });
  }

  await logEmail(type, to, "sent", email?.id ?? null);
  return Response.json({ ok: true, email_id: email?.id });
});
