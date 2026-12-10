import type { OpportunityType } from "@/shared/types/opportunity.types";
import type { ProfileMode } from "@/shared/types/user.types";

export const isProfileModeCompatibleWithOpportunity = (
  profileMode: ProfileMode | undefined,
  opportunityType: OpportunityType | undefined,
) => {
  const activeMode = profileMode ?? "ATHLETE";
  const type = opportunityType ?? "TRYOUT";

  return activeMode === "PROFESSIONAL" ? type === "JOB" : type === "TRYOUT";
};
