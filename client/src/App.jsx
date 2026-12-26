import { Suspense, lazy } from 'react'
import { BrowserRouter, Navigate, Route, Routes } from 'react-router-dom'
import { AuthProvider } from './context/AuthProvider'
import { ProtectedRoute } from './components/auth/ProtectedRoute'
import { LoadingScreen } from './components/ui/LoadingScreen'
import { ROLES } from './utils/roles'
// Eager: the pre-login shell (landing + auth + account-status screens).
import HomePage from './pages/HomePage'
import LoginPage from './pages/auth/LoginPage'
import RegisterPage from './pages/auth/RegisterPage'
import ForgotPasswordPage from './pages/auth/ForgotPasswordPage'
import ResetPasswordPage from './pages/auth/ResetPasswordPage'
import VerifyEmailPage from './pages/auth/VerifyEmailPage'
import AccountStatusPage from './pages/AccountStatusPage'

// Lazy: everything behind login (incl. the dashboard layout). Each route
// becomes its own chunk; shared deps (e.g. recharts, used only by the
// analytics/reports pages) split automatically — no manualChunks needed.
const DashboardLayout = lazy(() =>
  import('./components/layout/DashboardLayout').then((m) => ({ default: m.DashboardLayout })),
)
const JobsPage = lazy(() => import('./pages/jobs/JobsPage'))
const JobDetailsPage = lazy(() => import('./pages/jobs/JobDetailsPage'))
const StudentDashboardPage = lazy(() => import('./pages/student/StudentDashboardPage'))
const ApplicationsPage = lazy(() => import('./pages/student/ApplicationsPage'))
const StudentProfilePage = lazy(() => import('./pages/student/StudentProfilePage'))
const StudentInterviewsPage = lazy(() => import('./pages/student/StudentInterviewsPage'))
const EventsPage = lazy(() => import('./pages/student/EventsPage'))
const AlumniDashboardPage = lazy(() => import('./pages/alumni/AlumniDashboardPage'))
const AlumniProfilePage = lazy(() => import('./pages/alumni/AlumniProfilePage'))
const AlumniJobFormPage = lazy(() => import('./pages/alumni/AlumniJobFormPage'))
const AlumniApplicationsPage = lazy(() => import('./pages/alumni/AlumniApplicationsPage'))
const AlumniReferralsPage = lazy(() => import('./pages/alumni/AlumniReferralsPage'))
const RecruiterDashboardPage = lazy(() => import('./pages/recruiter/RecruiterDashboardPage'))
const CompanyProfilePage = lazy(() => import('./pages/recruiter/CompanyProfilePage'))
const RecruiterJobsPage = lazy(() => import('./pages/recruiter/RecruiterJobsPage'))
const JobFormPage = lazy(() => import('./pages/recruiter/JobFormPage'))
const ApplicantsPage = lazy(() => import('./pages/recruiter/ApplicantsPage'))
const ApplicantDetailPage = lazy(() => import('./pages/recruiter/ApplicantDetailPage'))
const CampusRecruitmentPage = lazy(() => import('./pages/recruiter/CampusRecruitmentPage'))
const FacultyDashboardPage = lazy(() => import('./pages/faculty/FacultyDashboardPage'))
const FacultyProfilePage = lazy(() => import('./pages/faculty/FacultyProfilePage'))
const FacultyStudentsPage = lazy(() => import('./pages/faculty/FacultyStudentsPage'))
const FacultyStudentReviewPage = lazy(() => import('./pages/faculty/FacultyStudentReviewPage'))
const FacultyEventsPage = lazy(() => import('./pages/faculty/FacultyEventsPage'))
const FacultyReportsPage = lazy(() => import('./pages/faculty/FacultyReportsPage'))
const AdminDashboardPage = lazy(() => import('./pages/admin/AdminDashboardPage'))
const AdminUsersPage = lazy(() => import('./pages/admin/AdminUsersPage'))
const AdminJobsPage = lazy(() => import('./pages/admin/AdminJobsPage'))
const AdminCompaniesPage = lazy(() => import('./pages/admin/AdminCompaniesPage'))
const AdminApplicationsPage = lazy(() => import('./pages/admin/AdminApplicationsPage'))
const AdminInterviewsPage = lazy(() => import('./pages/admin/AdminInterviewsPage'))
const AdminEventsPage = lazy(() => import('./pages/admin/AdminEventsPage'))
const AdminReportsPage = lazy(() => import('./pages/admin/AdminReportsPage'))
const AdminAnalyticsPage = lazy(() => import('./pages/admin/AdminAnalyticsPage'))
const AdminCampusPage = lazy(() => import('./pages/admin/AdminCampusPage'))
const MessagesPage = lazy(() => import('./pages/MessagesPage'))
const MessageThreadPage = lazy(() => import('./pages/MessageThreadPage'))
const NotificationsPage = lazy(() => import('./pages/NotificationsPage'))

export default function App() {
  return (
    <BrowserRouter>
      <AuthProvider>
        <Suspense fallback={<LoadingScreen />}>
        <Routes>
          <Route path="/" element={<HomePage />} />
          <Route path="/login" element={<LoginPage />} />
          <Route path="/register" element={<RegisterPage />} />
          <Route path="/forgot-password" element={<ForgotPasswordPage />} />
          <Route path="/reset-password" element={<ResetPasswordPage />} />
          <Route path="/verify-email" element={<VerifyEmailPage />} />
          <Route path="/account-status" element={<AccountStatusPage />} />

          <Route
            element={
              <ProtectedRoute allowedRoles={[ROLES.STUDENT, ROLES.ALUMNI]}>
                <DashboardLayout />
              </ProtectedRoute>
            }
          >
            <Route path="/jobs" element={<JobsPage />} />
            <Route path="/jobs/:id" element={<JobDetailsPage />} />
            <Route
              path="/student/dashboard"
              element={
                <ProtectedRoute allowedRoles={[ROLES.STUDENT]}>
                  <StudentDashboardPage />
                </ProtectedRoute>
              }
            />
            <Route
              path="/student/applications"
              element={
                <ProtectedRoute allowedRoles={[ROLES.STUDENT]}>
                  <ApplicationsPage />
                </ProtectedRoute>
              }
            />
            <Route
              path="/student/profile"
              element={
                <ProtectedRoute allowedRoles={[ROLES.STUDENT]}>
                  <StudentProfilePage />
                </ProtectedRoute>
              }
            />
            <Route
              path="/student/interviews"
              element={
                <ProtectedRoute allowedRoles={[ROLES.STUDENT]}>
                  <StudentInterviewsPage />
                </ProtectedRoute>
              }
            />
            <Route
              path="/student/events"
              element={
                <ProtectedRoute allowedRoles={[ROLES.STUDENT]}>
                  <EventsPage />
                </ProtectedRoute>
              }
            />
            <Route
              path="/alumni/dashboard"
              element={
                <ProtectedRoute allowedRoles={[ROLES.ALUMNI]}>
                  <AlumniDashboardPage />
                </ProtectedRoute>
              }
            />
            <Route
              path="/alumni/jobs/new"
              element={
                <ProtectedRoute allowedRoles={[ROLES.ALUMNI]}>
                  <AlumniJobFormPage />
                </ProtectedRoute>
              }
            />
            <Route
              path="/alumni/applications"
              element={
                <ProtectedRoute allowedRoles={[ROLES.ALUMNI]}>
                  <AlumniApplicationsPage />
                </ProtectedRoute>
              }
            />
            <Route
              path="/alumni/jobs/:jobId/applicants"
              element={
                <ProtectedRoute allowedRoles={[ROLES.ALUMNI]}>
                  <ApplicantsPage />
                </ProtectedRoute>
              }
            />
            <Route
              path="/alumni/applicants/:applicationId"
              element={
                <ProtectedRoute allowedRoles={[ROLES.ALUMNI]}>
                  <ApplicantDetailPage />
                </ProtectedRoute>
              }
            />
            <Route
              path="/alumni/referrals"
              element={
                <ProtectedRoute allowedRoles={[ROLES.ALUMNI]}>
                  <AlumniReferralsPage />
                </ProtectedRoute>
              }
            />
            <Route
              path="/alumni/profile"
              element={
                <ProtectedRoute allowedRoles={[ROLES.ALUMNI]}>
                  <AlumniProfilePage />
                </ProtectedRoute>
              }
            />
          </Route>

          <Route
            element={
              <ProtectedRoute allowedRoles={[ROLES.RECRUITER]}>
                <DashboardLayout />
              </ProtectedRoute>
            }
          >
            <Route path="/recruiter/dashboard" element={<RecruiterDashboardPage />} />
            <Route path="/recruiter/company" element={<CompanyProfilePage />} />
            <Route path="/recruiter/jobs" element={<RecruiterJobsPage />} />
            <Route path="/recruiter/jobs/new" element={<JobFormPage />} />
            <Route path="/recruiter/jobs/:jobId/edit" element={<JobFormPage />} />
            <Route path="/recruiter/jobs/:jobId/applicants" element={<ApplicantsPage />} />
            <Route path="/recruiter/applicants/:applicationId" element={<ApplicantDetailPage />} />
            <Route path="/recruiter/campus" element={<CampusRecruitmentPage />} />
          </Route>

          <Route
            element={
              <ProtectedRoute allowedRoles={[ROLES.FACULTY]}>
                <DashboardLayout />
              </ProtectedRoute>
            }
          >
            <Route path="/faculty/dashboard" element={<FacultyDashboardPage />} />
            <Route path="/faculty/profile" element={<FacultyProfilePage />} />
            <Route path="/faculty/students" element={<FacultyStudentsPage />} />
            <Route path="/faculty/students/:studentId" element={<FacultyStudentReviewPage />} />
            <Route path="/faculty/events" element={<FacultyEventsPage />} />
            <Route path="/faculty/reports" element={<FacultyReportsPage />} />
          </Route>

          <Route
            element={
              <ProtectedRoute allowedRoles={[ROLES.ADMIN]}>
                <DashboardLayout />
              </ProtectedRoute>
            }
          >
            <Route path="/admin/dashboard" element={<AdminDashboardPage />} />
            <Route path="/admin/users" element={<AdminUsersPage />} />
            <Route path="/admin/jobs" element={<AdminJobsPage />} />
            <Route path="/admin/companies" element={<AdminCompaniesPage />} />
            <Route path="/admin/applications" element={<AdminApplicationsPage />} />
            <Route path="/admin/interviews" element={<AdminInterviewsPage />} />
            <Route path="/admin/events" element={<AdminEventsPage />} />
            <Route path="/admin/reports" element={<AdminReportsPage />} />
            <Route path="/admin/analytics" element={<AdminAnalyticsPage />} />
            <Route path="/admin/campus" element={<AdminCampusPage />} />
          </Route>

          <Route
            element={
              <ProtectedRoute
                allowedRoles={[ROLES.STUDENT, ROLES.ALUMNI, ROLES.RECRUITER, ROLES.FACULTY, ROLES.ADMIN]}
              >
                <DashboardLayout />
              </ProtectedRoute>
            }
          >
            <Route path="/messages" element={<MessagesPage />} />
            <Route path="/messages/:conversationId" element={<MessageThreadPage />} />
            <Route path="/notifications" element={<NotificationsPage />} />
          </Route>

          <Route path="*" element={<Navigate to="/" replace />} />
        </Routes>
        </Suspense>
      </AuthProvider>
    </BrowserRouter>
  )
}