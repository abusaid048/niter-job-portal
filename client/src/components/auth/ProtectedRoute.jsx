import { Navigate, useLocation } from 'react-router-dom'
import { useAuth } from '../../hooks/useAuth'
import { LoadingScreen } from '../ui/LoadingScreen'
import { ProfileErrorScreen } from './ProfileErrorScreen'

export function ProtectedRoute({ allowedRoles, children }) {
  const { session, profile, role, status, loading } = useAuth()
  const location = useLocation()

  if (loading) {
    return <LoadingScreen />
  }

  if (!session) {
    return <Navigate to="/login" replace state={{ from: location.pathname }} />
  }

  // Profile missing or failed to load (settled): show a recoverable error
  // screen with retry/sign-out instead of spinning forever (B-08).
  // A loaded profile with a failed background refresh never reaches here.
  if (!profile) {
    return <ProfileErrorScreen />
  }

  // Account-status gate (B-01): only ACTIVE accounts may use protected
  // portal features. PENDING/SUSPENDED land on the status screen.
  // RLS enforces the same rule server-side; this is UX only.
  if (status !== 'ACTIVE') {
    return <Navigate to="/account-status" replace />
  }

  if (allowedRoles && !allowedRoles.includes(role)) {
    return <Navigate to="/" replace />
  }

  return children
}
