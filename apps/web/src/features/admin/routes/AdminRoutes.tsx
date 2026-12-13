import { lazy, Suspense } from "react";
import { Navigate, Outlet, Route, Routes } from "react-router-dom";
import { useAuthStore } from "@/features/auth/stores/useAuthStore";
import { isAdminUser } from "@/shared/lib/isAdminUser";
import { useSessionGuard } from "@/app/routes/useSessionGuard";
import { RouteFallback } from "@/app/routes/RouteFallback";

const AdminDashboardPage = lazy(() =>
  import("@/features/admin/pages/AdminDashboardPage").then((module) => ({
    default: module.AdminDashboardPage,
  })),
);
const AdminUsersPage = lazy(() =>
  import("@/features/admin/pages/AdminUsersPage").then((module) => ({
    default: module.AdminUsersPage,
  })),
);
const AdminReportsPage = lazy(() =>
  import("@/features/admin/pages/AdminReportsPage").then((module) => ({
    default: module.AdminReportsPage,
  })),
);
const ReportedPostsPage = lazy(() =>
  import("@/features/admin/pages/ReportedPostsPage").then((module) => ({
    default: module.ReportedPostsPage,
  })),
);
const ReportedOpportunitiesPage = lazy(() =>
  import("@/features/admin/pages/ReportedOpportunitiesPage").then((module) => ({
    default: module.ReportedOpportunitiesPage,
  })),
);
const ReportedCommentsPage = lazy(() =>
  import("@/features/admin/pages/ReportedCommentsPage").then((module) => ({
    default: module.ReportedCommentsPage,
  })),
);
const AdminModerationDemo = lazy(() =>
  import("@/features/admin/pages/AdminModerationDemo").then((module) => ({
    default: module.AdminModerationDemo,
  })),
);

function AdminProtectedRoutes() {
  const { isAuthenticated, user } = useAuthStore();
  const sessionState = useSessionGuard();

  if (!isAuthenticated) {
    return <Navigate to="/auth/login" replace />;
  }

  if (sessionState === "checking") {
    return null;
  }

  if (!isAdminUser(user)) {
    return <Navigate to="/" replace />;
  }

  return <Outlet />;
}

export function AdminRoutes() {
  return (
    <Suspense fallback={<RouteFallback />}>
      <Routes>
        <Route element={<AdminProtectedRoutes />}>
          <Route path="/" element={<AdminDashboardPage />} />
          <Route path="/dashboard" element={<AdminDashboardPage />} />
          <Route path="/users" element={<AdminUsersPage />} />
          <Route path="/reports" element={<AdminReportsPage />} />
          <Route path="/posts/reported" element={<ReportedPostsPage />} />
          <Route
            path="/opportunities/reported"
            element={<ReportedOpportunitiesPage />}
          />
          <Route path="/comments/reported" element={<ReportedCommentsPage />} />
          <Route path="/moderation-demo" element={<AdminModerationDemo />} />
        </Route>
      </Routes>
    </Suspense>
  );
}
