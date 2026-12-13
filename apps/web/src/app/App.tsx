import { lazy, Suspense } from "react";
import { Navigate, Route, Routes } from "react-router-dom";
import "./App.css";
import { ThemeProvider } from "@/shared/providers/ThemeProvider";
import { WebSocketProvider } from "@/app/providers/WebSocketProvider";
import { ApiHealthProvider } from "@/app/providers/ApiHealthProvider";
import { RouteFallback } from "@/app/routes/RouteFallback";
import { OnboardingController } from "@/features/onboarding/components/OnboardingController";
import { PrivateRoutes } from "@/app/routes/PrivateRoutes";
import { PostDetailPage } from "@/features/feed/pages/PostDetailPage";

const AuthRoutes = lazy(() =>
  import("@/features/auth/routes/AuthRoutes").then((module) => ({
    default: module.AuthRoutes,
  })),
);
const HomeRoutes = lazy(() =>
  import("@/features/feed/routes/HomeRoutes").then((module) => ({
    default: module.HomeRoutes,
  })),
);
const ProfileRoutes = lazy(() =>
  import("@/features/profile/routes/ProfileRoutes").then((module) => ({
    default: module.ProfileRoutes,
  })),
);
const OpportunityRoutes = lazy(() =>
  import("@/features/opportunities/routes/OpportunityRoutes").then(
    (module) => ({
      default: module.OpportunityRoutes,
    }),
  ),
);
const ChatRoutes = lazy(() =>
  import("@/features/chat/routes/ChatRoutes").then((module) => ({
    default: module.ChatRoutes,
  })),
);
const AdminRoutes = lazy(() =>
  import("@/features/admin/routes/AdminRoutes").then((module) => ({
    default: module.AdminRoutes,
  })),
);
const TermsOfUsePage = lazy(() =>
  import("@/features/legal/pages/TermsOfUsePage").then((module) => ({
    default: module.TermsOfUsePage,
  })),
);

function App() {
  return (
    <ThemeProvider defaultTheme="system" storageKey="vite-ui-theme">
      <ApiHealthProvider>
        <WebSocketProvider>
          <OnboardingController />
          <Suspense fallback={<RouteFallback />}>
            <Routes>
              <Route path="/auth/*" element={<AuthRoutes />} />
              <Route path="/home/*" element={<HomeRoutes />} />
              <Route element={<PrivateRoutes />}>
                <Route path="/post/:postId" element={<PostDetailPage />} />
              </Route>
              <Route path="/profile/*" element={<ProfileRoutes />} />
              <Route path="/opportunity/*" element={<OpportunityRoutes />} />
              <Route path="/chat/*" element={<ChatRoutes />} />
              <Route path="/admin/*" element={<AdminRoutes />} />
              <Route path="/terms" element={<TermsOfUsePage />} />
              <Route path="/*" element={<Navigate to="/home" replace />} />
            </Routes>
          </Suspense>
        </WebSocketProvider>
      </ApiHealthProvider>
    </ThemeProvider>
  );
}

export default App;
