import { APPLICATION_STATUS } from './labels'

// Email delivery is handled exclusively by database triggers
// (notify_application_status_change, notify_interview_scheduled,
// notify_job_approved, notify_application_submitted,
// notify_referral_created, notify_recommendation_created) which call
// the send-email Edge Function server-side with the service-role key.
//
// The browser must NEVER invoke send-email directly (B-03): the function
// now rejects non-service-role callers, and recipients must be derived
// from trusted database records, not client input. This stub keeps the
// existing fire-and-forget call sites working without sending anything.
export async function sendEmail(/* type, to, data */) {
  return
}

export function statusEmailMessage(newStatus) {
  switch (newStatus) {
    case 'SHORTLISTED':
      return 'You have been shortlisted. Your recruiter will reach out about next steps.'
    case 'INTERVIEW_SCHEDULED':
      return 'An interview has been scheduled for your application.'
    case 'SELECTED':
      return 'Congratulations! You have been selected.'
    case 'REJECTED':
      return 'Unfortunately your application was not successful this time.'
    default:
      return `Your application status is now "${APPLICATION_STATUS[newStatus] ?? newStatus}".`
  }
}
