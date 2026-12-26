import { useState } from 'react'
import { useAuth } from '../../hooks/useAuth'
import { AuthLayout } from './AuthLayout'

// Shown when a session exists but the public.users profile could not be
// loaded (network/DB error) or does not exist (B-08). Retry re-runs only
// the profile fetch — it never signs the user out. Sign out is an explicit
// user action for when the session cannot be recovered.
export function ProfileErrorScreen() {
  const { session, profile, profileError, profileLoading, retryProfile, signOut } = useAuth()
  const [signingOut, setSigningOut] = useState(false)

  const missing = !profile && !profileError

  async function onSignOut() {
    setSigningOut(true)
    await signOut()
  }

  return (
    <AuthLayout
      title="We couldn't load your account"
      subtitle={session?.user?.email ? `Signed in as ${session.user.email}` : undefined}
    >
      <div role="alert" className="alert alert-error text-sm">
        {missing
          ? 'We signed you in, but no account profile was found for this user. This can happen if registration did not finish setting up your account. Please sign out and contact a portal administrator.'
          : `Your account profile could not be loaded. This is usually a temporary network or server problem — your session is safe. Details: ${profileError}`}
      </div>
      <div className="mt-4 flex flex-col gap-2">
        <button
          type="button"
          className="btn btn-primary btn-block"
          disabled={profileLoading || signingOut}
          onClick={() => retryProfile()}
        >
          {profileLoading ? <span className="loading loading-spinner loading-sm" /> : 'Retry'}
        </button>
        <button
          type="button"
          className="btn btn-ghost btn-block"
          disabled={signingOut || profileLoading}
          onClick={onSignOut}
        >
          {signingOut ? <span className="loading loading-spinner loading-sm" /> : 'Sign out'}
        </button>
      </div>
    </AuthLayout>
  )
}
