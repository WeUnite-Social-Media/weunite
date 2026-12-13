import { Navigate, useParams } from "react-router-dom";
import {
  type PendingEmailFlow,
  savePendingEmail,
} from "@/features/auth/lib/pendingEmailSession";

/**
 * Old links carried the e-mail in the path (`/auth/verify-email/:email`). The e-mail now travels in
 * the router state / sessionStorage, so those links hand it over and land on the new route.
 */
export function LegacyEmailRedirect({
  flow,
  to,
}: {
  flow: PendingEmailFlow;
  to: string;
}) {
  const { email } = useParams();

  if (!email) {
    return <Navigate to={"/auth"} replace />;
  }

  savePendingEmail(flow, email);
  return <Navigate to={to} replace state={{ email }} />;
}
