import {
  Card,
  CardContent,
  CardHeader,
  CardTitle,
} from "@/shared/components/ui/card";
import type { Opportunity } from "@/shared/types/opportunity.types";
import { useState } from "react";
import {
  Avatar,
  AvatarFallback,
  AvatarImage,
} from "@/shared/components/ui/avatar";
import { getInitials } from "@/shared/utils/getInitials";
import { Badge } from "@/shared/components/ui/badge";
import { MapPin, Users, Calendar } from "lucide-react";
import { OpportunityDescription } from "./DescriptionOpportunity";

interface CardSuggestionOpportunityProps {
  opportunity: Opportunity;
}

export default function CardSuggestionOpportunity({
  opportunity,
}: CardSuggestionOpportunityProps) {
  const [isDescriptionOpen, setIsDescriptionOpen] = useState(false);

  const truncateText = (text: string, maxLength: number) => {
    if (text.length <= maxLength) return text;
    return text.substring(0, maxLength) + "...";
  };

  const handleViewMore = () => {
    setIsDescriptionOpen(true);
  };

  const initials = getInitials(opportunity.company?.name);

  return (
    <>
      <Card
        className="flex h-[15em] w-[18em] flex-shrink-0 cursor-pointer flex-col overflow-hidden"
        onClick={handleViewMore}
      >
        <CardHeader className="min-w-0 overflow-hidden pb-1">
          <div className="mb-0.5 flex min-w-0 items-center gap-2">
            <Avatar className="hover:cursor-pointer h-10 w-10">
              <AvatarImage
                src={opportunity.company?.profileImg}
                alt="company logo"
              />
              <AvatarFallback className="bg-third/10 text-third font-semibold text-xs">
                {initials}
              </AvatarFallback>
            </Avatar>
            <p className="min-w-0 truncate text-xs font-medium text-white">
              {opportunity.company?.name}
            </p>
          </div>

          <CardTitle className="line-clamp-2 min-w-0 break-words text-sm font-semibold text-sidebar-foreground">
            {truncateText(opportunity.title, 30)}
          </CardTitle>
        </CardHeader>

        <CardContent className="flex min-w-0 flex-1 flex-col gap-2 overflow-hidden pb-3">
          {/* Skills - Duas qualidades */}
          <div className="flex min-w-0 items-center gap-1 overflow-hidden">
            {opportunity.skills?.slice(0, 2).map((skill) => (
              <Badge
                key={skill.id}
                variant="secondary"
                className="min-w-0 flex-1 shrink text-xs"
              >
                <span className="min-w-0 truncate">{skill.name}</span>
              </Badge>
            ))}
            {opportunity.skills && opportunity.skills.length > 2 && (
              <span className="ml-1 shrink-0 text-xs text-muted-foreground">
                +{opportunity.skills.length - 2}
              </span>
            )}
          </div>

          {/* Location */}
          <div className="flex min-w-0 items-center gap-1.5 text-xs text-muted-foreground">
            <MapPin className="h-3.5 w-3.5 flex-shrink-0" />
            <span className="min-w-0 truncate">{opportunity.location}</span>
          </div>

          {/* Date and Candidates - Lado a lado padronizado */}
          <div className="mt-auto flex min-w-0 items-center justify-between gap-2 pt-2 text-xs text-muted-foreground">
            <div className="flex min-w-0 flex-1 items-center gap-1">
              <Calendar className="h-3.5 w-3.5 flex-shrink-0" />
              <span className="min-w-0 truncate">
                {new Date(opportunity.createdAt).toLocaleDateString()}
              </span>
            </div>
            <div className="flex shrink-0 items-center justify-end gap-1">
              <Users className="h-3.5 w-3.5 flex-shrink-0" />
              <span>{opportunity.subscribers?.length || 0}</span>
            </div>
          </div>
        </CardContent>
      </Card>

      <OpportunityDescription
        isOpen={isDescriptionOpen}
        onOpenChange={setIsDescriptionOpen}
        opportunity={opportunity}
      />
    </>
  );
}
