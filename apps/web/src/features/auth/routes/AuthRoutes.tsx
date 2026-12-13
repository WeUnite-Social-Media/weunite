import { Navigate, Route, Routes } from "react-router-dom";
import { LegacyEmailRedirect } from "@/features/auth/components/LegacyEmailRedirect";
import { PublicRoutes } from "@/app/routes/PublicRoutes";
import { VerifyResetToken } from "@/features/auth/pages/VerifyResetToken";
import { SendResetPassword } from "@/features/auth/pages/SendResetPassword";
import { VerifyEmail } from "@/features/auth/pages/VerifyEmail";
import { Index } from "@/features/auth/pages/Index";
import { ResetPassword } from "@/features/auth/pages/ResetPassword";

export function AuthRoutes() {
  return (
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
  );
}
