import { useCallback, useEffect, useRef, useState } from 'react'
import { AuthContext } from './AuthContext'
import { supabase } from '../lib/supabase'

export function AuthProvider({ children }) {
  const [session, setSession] = useState(null)
  const [profile, setProfile] = useState(null)
  // `loading` = initial session+profile settle. `profileLoading` = any
  // profile fetch in flight (incl. retries). `profileError` = last fetch
  // error message. A settled load with session && !profile means either
  // profileError (network/DB failure) or a missing users row — both are
  // surfaced by ProfileErrorScreen instead of an infinite spinner (B-08).
  const [loading, setLoading] = useState(true)
  const [profileLoading, setProfileLoading] = useState(false)
  const [profileError, setProfileError] = useState(null)

  const inFlightRef = useRef(null)
  const loadedForRef = useRef(null)

  const role = profile?.role ?? null
  const status = profile?.status ?? null

  const loadProfile = useCallback(async (userId, { force = false } = {}) => {
    if (!userId) {
      setProfile(null)
      setProfileError(null)
      setProfileLoading(false)
      loadedForRef.current = null
      return null
    }
    // De-duplicate concurrent loads for the same user.
    if (inFlightRef.current?.userId === userId) {
      return inFlightRef.current.promise
    }
    // Already settled for this user (e.g. TOKEN_REFRESHED): don't refetch.
    if (!force && loadedForRef.current === userId) {
      return null
    }
    setProfileLoading(true)
    const promise = (async () => {
      try {
        const { data, error } = await supabase
          .from('users')
          .select('*')
          .eq('id', userId)
          .maybeSingle()
        if (error) {
          // Keep any previously loaded profile: a failed refresh must
          // never disrupt a signed-in user over a temporary error.
          setProfileError(error.message)
          return null
        }
        setProfile(data ?? null)
        setProfileError(null)
        loadedForRef.current = userId
        return data
      } catch (err) {
        setProfileError(err?.message ?? 'Failed to load profile')
        return null
      } finally {
        setProfileLoading(false)
        if (inFlightRef.current?.userId === userId) {
          inFlightRef.current = null
        }
      }
    })()
    inFlightRef.current = { userId, promise }
    return promise
  }, [])

  useEffect(() => {
    let active = true

    supabase.auth.getSession().then(async ({ data }) => {
      if (!active) return
      setSession(data.session)
      await loadProfile(data.session?.user?.id)
      if (active) setLoading(false)
    })

    const { data: listener } = supabase.auth.onAuthStateChange((event, newSession) => {
      setSession(newSession)
      const userId = newSession?.user?.id
      if (!userId) {
        loadedForRef.current = null
        setProfile(null)
        setProfileError(null)
        return
      }
      if (event === 'TOKEN_REFRESHED' && loadedForRef.current === userId) {
        return
      }
      loadProfile(userId)
    })

    return () => {
      active = false
      listener.subscription.unsubscribe()
    }
  }, [loadProfile])

  const retryProfile = useCallback(() => {
    const userId = session?.user?.id
    if (!userId) return Promise.resolve(null)
    return loadProfile(userId, { force: true })
  }, [loadProfile, session])

  function signUp({ name, email, password, role }) {
    return supabase.auth.signUp({
      email,
      password,
      options: {
        data: { name, role },
        emailRedirectTo: `${window.location.origin}/login?verified=true`,
      },
    })
  }

  function signIn({ email, password }) {
    return supabase.auth.signInWithPassword({ email, password })
  }

  function signOut() {
    return supabase.auth.signOut()
  }

  function resetPassword(email) {
    return supabase.auth.resetPasswordForEmail(email, {
      emailRedirectTo: `${window.location.origin}/reset-password`,
    })
  }

  function updatePassword(newPassword) {
    return supabase.auth.updateUser({ password: newPassword })
  }

  const value = {
    session,
    profile,
    role,
    status,
    loading,
    profileLoading,
    profileError,
    retryProfile,
    signUp,
    signIn,
    signOut,
    resetPassword,
    updatePassword,
  }

  return <AuthContext.Provider value={value}>{children}</AuthContext.Provider>
}
