import { Input } from "@/shared/components/ui/input";
import { Search } from "lucide-react";

interface OpportunitySearchProps {
  searchTerm: string;
  onSearchChange: (value: string) => void;
  placeholder?: string;
}

export default function OpportunitySearch({
  searchTerm,
  onSearchChange,
  placeholder = "Buscar oportunidades...",
}: OpportunitySearchProps) {
  return (
    <div className="w-[96vw] max-w-[45em] ml-2 md:ml-0">
      <div className="relative">
        <Search
          className="absolute left-3 top-1/2 -translate-y-1/2 h-4 w-4 text-muted-foreground"
          aria-hidden="true"
        />
        <Input
          aria-label="Buscar oportunidades"
          placeholder={placeholder}
          value={searchTerm}
          onChange={(e) => onSearchChange(e.target.value)}
          className="pl-10 h-[5vh] w-full bg-card border-border focus:border-third focus:ring-1 focus:ring-third/20"
        />
      </div>
    </div>
  );
}
