import { lazy, Suspense } from "react";
import { Navigate, Route, Routes } from "react-router-dom";
import { PublicRoutes } from "@/app/routes/PublicRoutes";
import { RouteFallback } from "@/app/routes/RouteFallback";
import { LegacyEmailRedirect } from "@/features/auth/components/LegacyEmailRedirect";

const Index = lazy(() =>
  import("@/features/auth/pages/Index").then((module) => ({
    default: module.Index,
  })),
);
const VerifyEmail = lazy(() =>
  import("@/features/auth/pages/VerifyEmail").then((module) => ({
    default: module.VerifyEmail,
  })),
);
const SendResetPassword = lazy(() =>
  import("@/features/auth/pages/SendResetPassword").then((module) => ({
    default: module.SendResetPassword,
  })),
);
const VerifyResetToken = lazy(() =>
  import("@/features/auth/pages/VerifyResetToken").then((module) => ({
    default: module.VerifyResetToken,
  })),
);
const ResetPassword = lazy(() =>
  import("@/features/auth/pages/ResetPassword").then((module) => ({
    default: module.ResetPassword,
  })),
);

export function AuthRoutes() {
  return (
    <Suspense fallback={<RouteFallback />}>
      <Routes>
        <Route element={<PublicRoutes />}>
          <Route path={"*"} element={<Index />} />
          <Route path={"verify-email"} element={<VerifyEmail />} />
          {/* Old links carried the e-mail in the path: hand it over and land on the new route. */}
          <Route
            path={"verify-email/:email"}
            element={
              <LegacyEmailRedirect
                flow={"verify-email"}
                to={"/auth/verify-email"}
              />
            }
          />
          <Route path={"send-reset-password"} element={<SendResetPassword />} />
          <Route path={"verify-reset-token"} element={<VerifyResetToken />} />
          <Route
            path={"verify-reset-token/:email"}
            element={
              <LegacyEmailRedirect
                flow={"verify-reset-token"}
                to={"/auth/verify-reset-token"}
              />
            }
          />
          <Route path={"reset-password"} element={<ResetPassword />} />
          {/* Old links carried only the code in the path; without the e-mail the reset cannot be
              completed, so they restart the recovery. */}
          <Route
            path={"reset-password/:verificationToken"}
            element={<Navigate to={"/auth/reset-password"} replace />}
          />
        </Route>
      </Routes>
    </Suspense>
  );
}
