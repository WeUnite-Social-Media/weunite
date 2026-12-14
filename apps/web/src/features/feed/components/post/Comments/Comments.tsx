import {
  Drawer,
  DrawerClose,
  DrawerContent,
  DrawerHeader,
  DrawerTitle,
} from "@/shared/components/ui/drawer";
import { Button } from "@/shared/components/ui/button";
import type { PostCard } from "@/shared/types/post.types";
import { X as CloseIcon } from "lucide-react";
import { useCallback, useEffect, useRef, useState } from "react";
import type { UIEvent } from "react";
import { useNavigate } from "react-router-dom";
import Post from "@/features/feed/components/post/Post";
import PostMedia from "@/features/feed/components/post/PostMedia";
import Comment from "@/features/feed/components/post/Comments/Comment";
import {
  Avatar,
  AvatarFallback,
  AvatarImage,
} from "@/shared/components/ui/avatar";
import { Textarea } from "@/shared/components/ui/textarea";
import { useAuthStore } from "@/features/auth/stores/useAuthStore";
import { useBreakpoints } from "@/shared/hooks/useBreakpoints";
import {
  Dialog,
  DialogContent,
  DialogTitle,
} from "@/shared/components/ui/dialog";
import {
  useCreateComment,
  useGetComments,
} from "@/features/feed/state/useComments";
import type { Comment as CommentType } from "@/shared/types/comment.types";
import { getInitials } from "@/shared/utils/getInitials";

const COMMENT_LIMIT = 500;

interface CommentsProps {
  isOpen?: boolean;
  onOpenChange?: (open: boolean) => void;
  post: PostCard;
  targetCommentId?: number | null;
}

export default function Comments({
  isOpen,
  onOpenChange,
  post,
  targetCommentId,
}: CommentsProps) {
  const [commentText, setCommentText] = useState("");
  const commentsScrollRef = useRef<HTMLDivElement | null>(null);
  const loadMoreRef = useRef<HTMLDivElement | null>(null);

  const { user } = useAuthStore();
  const navigate = useNavigate();

  const currentUserInitials = getInitials(user?.name);
  const postAuthorInitials = getInitials(post.user.name);

  const { commentDesktop } = useBreakpoints();
  const {
    data,
    fetchNextPage,
    hasNextPage,
    isError: isCommentsError,
    isFetchingNextPage,
    isLoading: isCommentsLoading,
  } = useGetComments(Number(post.id), { enabled: isOpen === true });

  const comments = (data?.pages.flatMap((page) => page.data?.content ?? []) ||
    []) as CommentType[];
  const createComment = useCreateComment();

  useEffect(() => {
    if (!isOpen || !targetCommentId || comments.length === 0) {
      return;
    }

    const commentElement = document.getElementById(
      `comment-${targetCommentId}`,
    );

    if (!commentElement) {
      return;
    }

    commentElement.scrollIntoView({ behavior: "smooth", block: "center" });
  }, [comments.length, isOpen, targetCommentId]);

  const loadNextCommentsPage = useCallback(() => {
    if (hasNextPage && !isFetchingNextPage) {
      void fetchNextPage();
    }
  }, [fetchNextPage, hasNextPage, isFetchingNextPage]);

  const handleCommentsScroll = (event: UIEvent<HTMLDivElement>) => {
    const target = event.currentTarget;
    const distanceFromBottom =
      target.scrollHeight - target.scrollTop - target.clientHeight;

    if (distanceFromBottom < 240) {
      loadNextCommentsPage();
    }
  };

  useEffect(() => {
    const loadMoreElement = loadMoreRef.current;

    if (!loadMoreElement || !hasNextPage || isFetchingNextPage) {
      return;
    }

    const observer = new IntersectionObserver(
      (entries) => {
        const [entry] = entries;
        if (entry?.isIntersecting && hasNextPage && !isFetchingNextPage) {
          loadNextCommentsPage();
        }
      },
      { root: commentsScrollRef.current, rootMargin: "160px" },
    );

    observer.observe(loadMoreElement);

    return () => {
      observer.disconnect();
    };
  }, [hasNextPage, isFetchingNextPage, loadNextCommentsPage, comments.length]);

  const handleCreateComment = () => {
    if (!user || !commentText.trim()) return;

    createComment.mutate(
      {
        data: { text: commentText, image: null },
        userId: Number(user.id),
        postId: Number(post.id),
      },
      {
        onSuccess: (result: { success: boolean }) => {
          if (result.success) {
            setCommentText("");
          }
        },
      },
    );
  };

  const handlePostAuthorClick = () => {
    if (post.user.id === user?.id) {
      navigate("/profile");
      return;
    }

    navigate(`/profile/${post.user.username}`);
  };

  const renderCommentsList = () => {
    if (isCommentsLoading) {
      return (
        <p className="py-4 text-center text-muted-foreground">
          Carregando comentários...
        </p>
      );
    }

    if (isCommentsError) {
      return (
        <p className="py-4 text-center text-red-500">
          Erro ao carregar comentários.
        </p>
      );
    }

    if (!comments.length) {
      return (
        <p className="py-4 text-center text-muted-foreground">
          Nenhum comentário ainda.
        </p>
      );
    }

    return comments.map((comment) => (
      <Comment key={comment.id} comment={comment} />
    ));
  };

  const renderCommentsSentinel = () => {
    if (!hasNextPage || !comments.length) {
      return null;
    }

    return (
      <div
        ref={loadMoreRef}
        className="flex justify-center py-4 text-sm text-muted-foreground"
      >
        {isFetchingNextPage ? "Carregando..." : null}
      </div>
    );
  };

  if (!commentDesktop) {
    return (
      <Drawer open={isOpen} onOpenChange={onOpenChange}>
        <DrawerContent
          className="mt-0 flex h-[100vh] flex-col data-[vaul-drawer-direction=bottom]:max-h-[100vh]"
          aria-describedby={undefined}
        >
          <DrawerHeader className="flex-shrink-0 px-6 pt-4">
            <DrawerClose
              aria-label="Fechar comentários"
              className="absolute right-4 rounded-sm transition-opacity"
            >
              <CloseIcon
                className="h-5 w-5 hover:cursor-pointer"
                aria-hidden="true"
              />
            </DrawerClose>
            <DrawerTitle>Comentários</DrawerTitle>
          </DrawerHeader>

          <div
            ref={commentsScrollRef}
            onScroll={handleCommentsScroll}
            className="scrollbar-thumb flex w-full flex-col items-center overflow-y-auto"
          >
            <Post post={post} />

            <div className="flex w-full max-w-[45em] gap-4 border-y border-foreground/30 px-4 py-3">
              <Avatar>
                <AvatarImage
                  src={user?.profileImg}
                  alt={
                    user?.username
                      ? `Foto de perfil de ${user.username}`
                      : "Sua foto de perfil"
                  }
                />
                <AvatarFallback>{currentUserInitials}</AvatarFallback>
              </Avatar>

              <div className="w-full max-w-full min-w-0">
                <p className="mb-1 text-sm text-muted-foreground">
                  Respondendo a{" "}
                  <button
                    type="button"
                    className="text-sky-500 hover:cursor-pointer"
                    onClick={handlePostAuthorClick}
                  >
                    @{post.user.username}
                  </button>
                </p>

                <Textarea
                  aria-label="Escrever comentário"
                  placeholder="Postar sua resposta"
                  className="max-h-[30vh] min-h-[6em] w-full resize-none border-none p-0 text-sm shadow-none focus-visible:ring-0"
                  value={commentText}
                  maxLength={COMMENT_LIMIT}
                  onChange={(e) => setCommentText(e.target.value)}
                />

                <div className="flex items-center justify-between">
                  <div className="text-xs text-muted-foreground">
                    {commentText.length}/{COMMENT_LIMIT}
                  </div>

                  <Button
                    className="bg-primary hover:bg-primary/90"
                    size="sm"
                    onClick={handleCreateComment}
                    disabled={createComment.isPending || !commentText.trim()}
                    aria-busy={createComment.isPending}
                  >
                    {createComment.isPending ? "Publicando..." : "Publicar"}
                  </Button>
                </div>
              </div>
            </div>

            <div className="w-full max-w-[45em] p-2">
              {renderCommentsList()}
              {renderCommentsSentinel()}
            </div>
          </div>
        </DrawerContent>
      </Drawer>
    );
  }

  return (
    <Dialog open={isOpen} onOpenChange={onOpenChange}>
      <DialogContent
        className={`${
          post.imageUrl ? "max-w-6xl" : "max-w-3xl"
        } h-[90vh] w-[90vw] overflow-hidden rounded-xl p-0`}
        aria-describedby={undefined}
      >
        <DialogTitle className="sr-only">Comentários da publicação</DialogTitle>

        <DrawerClose
          aria-label="Fechar comentários"
          className="absolute right-4 top-4 z-10 rounded-sm transition-opacity"
        >
          <CloseIcon
            className="h-5 w-5 hover:cursor-pointer"
            aria-hidden="true"
          />
        </DrawerClose>

        <div className="flex h-full w-full">
          {post.imageUrl ? (
            <div className="flex h-full w-1/2 items-center justify-center bg-muted/40 p-6">
              <PostMedia
                mediaUrl={post.imageUrl}
                mediaType={post.mediaType}
                className="mb-0 max-h-[72vh] max-w-[92%] rounded-md object-contain shadow-sm"
              />
            </div>
          ) : null}

          <div
            className={`${post.imageUrl ? "w-1/2" : "w-full"} flex flex-col`}
          >
            <div className="z-2 flex gap-2 border-b bg-card p-4">
              <Avatar
                className="hover:cursor-pointer"
                onClick={handlePostAuthorClick}
              >
                <AvatarImage
                  src={post.user.profileImg ?? undefined}
                  alt={`Foto de perfil de ${post.user.username}`}
                />
                <AvatarFallback>{postAuthorInitials}</AvatarFallback>
              </Avatar>

              <div className="flex flex-col">
                <button
                  type="button"
                  className="w-fit font-semibold hover:cursor-pointer"
                  onClick={handlePostAuthorClick}
                >
                  {post.user.username}
                </button>
                <p className="whitespace-pre-wrap break-words text-sm text-muted-foreground">
                  {post.text}
                </p>
              </div>
            </div>

            <div
              ref={commentsScrollRef}
              onScroll={handleCommentsScroll}
              className="scrollbar-thumb flex-1 max-h-[62vh] overflow-y-auto p-4"
            >
              <div className="space-y-4">
                {renderCommentsList()}
                {renderCommentsSentinel()}
              </div>
            </div>

            <div className="flex gap-4 border-t bg-card p-4">
              <Avatar>
                <AvatarImage
                  src={user?.profileImg}
                  alt={
                    user?.username
                      ? `Foto de perfil de ${user.username}`
                      : "Sua foto de perfil"
                  }
                />
                <AvatarFallback>{currentUserInitials}</AvatarFallback>
              </Avatar>

              <div className="flex-1">
                <Textarea
                  aria-label="Escrever comentário"
                  placeholder="Postar sua resposta"
                  className="max-h-[20vh] min-h-[4em] w-full resize-none border-none p-0 text-sm shadow-none focus-visible:ring-0"
                  value={commentText}
                  maxLength={COMMENT_LIMIT}
                  onChange={(e) => setCommentText(e.target.value)}
                />

                <div className="flex items-center justify-between">
                  <div className="text-xs text-muted-foreground">
                    {commentText.length}/{COMMENT_LIMIT}
                  </div>

                  <Button
                    className="bg-primary hover:bg-primary/90"
                    size="sm"
                    onClick={handleCreateComment}
                    disabled={createComment.isPending || !commentText.trim()}
                    aria-busy={createComment.isPending}
                  >
                    {createComment.isPending ? "Publicando..." : "Publicar"}
                  </Button>
                </div>
              </div>
            </div>
          </div>
        </div>
      </DialogContent>
    </Dialog>
  );
}
