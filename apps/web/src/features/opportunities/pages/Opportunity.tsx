import FeedOpportunity from "@/features/opportunities/components/FeedOpportunity";
import {
  Tabs,
  TabsContent,
  TabsList,
  TabsTrigger,
} from "@/shared/components/ui/tabs";

export function Opportunity() {
  return (
    <div className="relative min-h-screen">
      <Tabs defaultValue="TRYOUT" className="w-full">
        <TabsList className="mx-auto mt-4 grid h-11 w-[96vw] max-w-[45em] grid-cols-2">
          <TabsTrigger value="TRYOUT">Peneiras</TabsTrigger>
          <TabsTrigger value="JOB">Vagas de emprego</TabsTrigger>
        </TabsList>
        <TabsContent value="TRYOUT" className="mt-0">
          <FeedOpportunity type="TRYOUT" />
        </TabsContent>
        <TabsContent value="JOB" className="mt-0">
          <FeedOpportunity type="JOB" />
        </TabsContent>
      </Tabs>
    </div>
  );
}
