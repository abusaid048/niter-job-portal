import { useState } from 'react'
import { Navigate } from 'react-router-dom'
import { useAuth } from '../hooks/useAuth'
import { AuthLayout } from '../components/auth/AuthLayout'
import { LoadingScreen } from '../components/ui/LoadingScreen'
import { ProfileErrorScreen } from '../components/auth/ProfileErrorScreen'
import { roleHome } from '../utils/roles'

export default function AccountStatusPage() {
  const { session, profile, status, loading, signOut } = useAuth()
  const [signingOut, setSigningOut] = useState(false)

  if (loading) {
    return <LoadingScreen />
  }

  if (!session) {
    return <Navigate to="/login" replace />
  }

  if (!profile) {
    return <ProfileErrorScreen />
  }

  // Activated (e.g. admin approved while this tab was open): go to the dashboard.
  if (status === 'ACTIVE') {
    return <Navigate to={roleHome(profile?.role)} replace />
  }

  const suspended = status === 'SUSPENDED'

  async function onSignOut() {
    setSigningOut(true)
    await signOut()
  }

  return (
    <AuthLayout
      title={suspended ? 'Account suspended' : 'Account pending approval'}
      subtitle={
        suspended
          ? 'Your access to the NITER Job Portal has been suspended.'
          : 'Your registration has been received and is awaiting approval.'
      }
    >
      <div role="alert" className={`alert text-sm ${suspended ? 'alert-error' : 'alert-warning'}`}>
        {suspended
          ? 'You cannot sign in to the portal while your account is suspended. If you believe this is a mistake, please contact a portal administrator.'
          : 'An administrator needs to approve your account before you can use the portal. You will be able to sign in normally once your account is activated.'}
      </div>
      <button type="button" className="btn btn-primary btn-block mt-4" disabled={signingOut} onClick={onSignOut}>
        {signingOut ? <span className="loading loading-spinner loading-sm" /> : 'Sign out'}
      </button>
    </AuthLayout>
  )
}
