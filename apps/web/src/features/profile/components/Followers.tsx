import {
  Drawer,
  DrawerClose,
  DrawerContent,
  DrawerHeader,
  DrawerTitle,
} from "@/shared/components/ui/drawer";
import { X as CloseIcon } from "lucide-react";
import { Input } from "@/shared/components/ui/input";
import { useBreakpoints } from "@/shared/hooks/useBreakpoints";
import {
  Dialog,
  DialogClose,
  DialogContent,
  DialogHeader,
  DialogTitle,
} from "@/shared/components/ui/dialog";
import CardFollowing from "./CardFollowing";
import { useGetFollowers } from "@/features/profile/state/useFollow";
import type { Follower } from "@/shared/types/follower.type";
import { useEffect, useRef } from "react";

interface FollowersProps {
  isOpen?: boolean;
  onOpenChange?: (isOpen: boolean) => void;
  userId: number;
}

export default function Followers({
  isOpen,
  onOpenChange,
  userId,
}: FollowersProps) {
  const { isDesktop, isTablet } = useBreakpoints();
  const {
    data: followersData,
    error,
    fetchNextPage,
    hasNextPage,
    isFetchingNextPage,
    isLoading,
  } = useGetFollowers(userId);
  const loadMoreRef = useRef<HTMLDivElement | null>(null);

  useEffect(() => {
    const loadMoreElement = loadMoreRef.current;

    if (!loadMoreElement || !hasNextPage || isFetchingNextPage) {
      return;
    }

    const observer = new IntersectionObserver(
      ([entry]) => {
        if (entry?.isIntersecting && hasNextPage && !isFetchingNextPage) {
          void fetchNextPage();
        }
      },
      { rootMargin: "160px" },
    );

    observer.observe(loadMoreElement);

    return () => observer.disconnect();
  }, [fetchNextPage, hasNextPage, isFetchingNextPage, followersData]);

  const handleClose = () => {
    if (onOpenChange) onOpenChange(false);
  };

  const renderFollowersList = () => {
    if (error) {
      return <p>Erro ao carregar seguidores.</p>;
    }
    if (isLoading) {
      return <p>Carregando seguidores...</p>;
    }

    const pages = followersData?.pages ?? [];
    const failedPage = pages.find((page) => !page.success);

    if (failedPage) {
      // 403: private account the viewer does not follow (message from the API).
      return <p>{failedPage.error || "Erro ao buscar seguidores."}</p>;
    }

    const followers = pages.flatMap((page) => page.data?.data ?? []);
    if (!followers || !Array.isArray(followers) || followers.length === 0) {
      return <p>Nenhum seguidor encontrado.</p>;
    }

    return (
      <>
        {followers.map((follower: Follower) => (
          <CardFollowing
            key={follower.id}
            user={follower.follower}
            onUserClick={handleClose}
          />
        ))}

        {hasNextPage ? (
          <div
            ref={loadMoreRef}
            className="py-4 text-center text-sm text-muted-foreground"
          >
            {isFetchingNextPage ? "Carregando..." : null}
          </div>
        ) : null}
      </>
    );
  };

  if (!isDesktop && isTablet) {
    return (
      <Drawer open={isOpen} onOpenChange={onOpenChange}>
        <DrawerContent
          className="h-[100vh] data-[vaul-drawer-direction=bottom]:max-h-[100vh] mt-0"
          aria-describedby={undefined}
        >
          <DrawerHeader className="pt-8 px-6 relative">
            <DrawerClose
              aria-label="Fechar seguidores"
              className="absolute rounded-sm transition-opacity right-4"
            >
              <CloseIcon
                className="h-5 w-5 hover:cursor-pointer"
                aria-hidden="true"
              />
            </DrawerClose>
            <DrawerTitle className="mb-4">Seguidores</DrawerTitle>
            <div className="relative">
              <Input
                placeholder="Pesquisar..."
                aria-label="Pesquisar seguidores"
              />
            </div>
          </DrawerHeader>
          <div
            className="flex flex-col flex-1 overflow-y-auto"
            style={{
              scrollbarWidth: "thin",
              scrollbarColor: "transparent transparent",
            }}
            onMouseEnter={(e) => {
              e.currentTarget.style.scrollbarColor =
                "rgba(0,0,0,0.3) transparent";
            }}
            onMouseLeave={(e) => {
              e.currentTarget.style.scrollbarColor = "transparent transparent";
            }}
          >
            {renderFollowersList()}
          </div>
        </DrawerContent>
      </Drawer>
    );
  }
  return (
    <Dialog open={isOpen} onOpenChange={onOpenChange}>
      <DialogContent
        className="h-[80vh] w-[70vw] xl:max-w-[50vw] flex flex-col"
        aria-describedby={undefined}
      >
        <DialogHeader>
          <DialogTitle>Seguidores</DialogTitle>
          <DialogClose />
          <div className="relative">
            <Input
              placeholder="Pesquisar..."
              aria-label="Pesquisar seguidores"
            />
          </div>
        </DialogHeader>
        <div
          className="flex flex-col flex-1 overflow-y-auto"
          style={{
            scrollbarWidth: "thin",
            scrollbarColor: "transparent transparent",
          }}
          onMouseEnter={(e) => {
            e.currentTarget.style.scrollbarColor =
              "rgba(0,0,0,0.3) transparent";
          }}
          onMouseLeave={(e) => {
            e.currentTarget.style.scrollbarColor = "transparent transparent";
          }}
        >
          {renderFollowersList()}
        </div>
      </DialogContent>
    </Dialog>
  );
}
