import { lazy, Suspense } from "react";
import { Route, Routes } from "react-router-dom";
import { PrivateRoutes } from "@/app/routes/PrivateRoutes";
import { RouteFallback } from "@/app/routes/RouteFallback";

const Opportunity = lazy(() =>
  import("@/features/opportunities/pages/Opportunity").then((module) => ({
    default: module.Opportunity,
  })),
);
const MyOpportunities = lazy(() =>
  import("@/features/opportunities/pages/MyOpportunities").then((module) => ({
    default: module.MyOpportunities,
  })),
);
const OpportunitySubscribersPage = lazy(() =>
  import("@/features/opportunities/pages/OpportunitySubscribersPage").then(
    (module) => ({
      default: module.OpportunitySubscribersPage,
    }),
  ),
);
const SavedOpportunitiesPage = lazy(() =>
  import("@/features/opportunities/pages/SavedOpportunitiesPage").then(
    (module) => ({
      default: module.SavedOpportunitiesPage,
    }),
  ),
);

export function OpportunityRoutes() {
  return (
    <Suspense fallback={<RouteFallback />}>
      <Routes>
        <Route element={<PrivateRoutes />}>
          <Route path="/" element={<Opportunity />} />
          <Route path="/my-opportunities" element={<MyOpportunities />} />
          <Route path="/saved" element={<SavedOpportunitiesPage />} />
          <Route
            path="/:opportunityId/subscribers"
            element={<OpportunitySubscribersPage />}
          />
        </Route>
      </Routes>
    </Suspense>
  );
}
