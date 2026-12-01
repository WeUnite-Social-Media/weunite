import { useParams } from "react-router-dom";
import Comment from "@/features/feed/components/post/Comments/Comment";
import Post from "@/features/feed/components/post/Post";
import PostSkeleton from "@/features/feed/components/post/PostSkeleton";
import { useGetComments } from "@/features/feed/state/useComments";
import { useGetPost } from "@/features/feed/state/usePosts";

export function PostDetailPage() {
  const { postId } = useParams<{ postId: string }>();
  const numericPostId = Number(postId);
  const postQuery = useGetPost(numericPostId);
  const commentsQuery = useGetComments(numericPostId, {
    enabled: Number.isInteger(numericPostId) && numericPostId > 0,
  });
  const commentsPages = commentsQuery.data?.pages ?? [];
  const firstCommentsPage = commentsPages[0];
  const comments = commentsPages.flatMap((page) => page.data?.content ?? []);
  const commentsCount =
    firstCommentsPage?.data?.totalElements ?? comments.length;
  const hasCommentsError =
    commentsQuery.isError ||
    (firstCommentsPage !== undefined && !firstCommentsPage.success);

  return (
    <main className="mx-auto flex min-h-screen w-full max-w-[45em] justify-center px-2 py-4">
      {postQuery.isLoading ? (
        <PostSkeleton />
      ) : postQuery.isError ||
        !postQuery.data?.success ||
        !postQuery.data.data ? (
        <div className="w-full rounded-xl border p-6 text-center">
          <p className="font-medium">
            Não foi possível carregar esta publicação.
          </p>
          <button
            type="button"
            className="mt-3 rounded-md border px-4 py-2"
            onClick={() => postQuery.refetch()}
          >
            Tentar novamente
          </button>
        </div>
      ) : (
        <div className="w-full">
          <Post post={postQuery.data.data} />

          <section
            aria-labelledby="post-comments-heading"
            className="mx-auto mt-6 w-full max-w-[45em]"
          >
            <h2
              id="post-comments-heading"
              className="mb-3 text-lg font-semibold"
            >
              Comentários ({commentsCount})
            </h2>

            {commentsQuery.isLoading ? (
              <p className="py-4 text-center text-muted-foreground">
                Carregando comentários...
              </p>
            ) : hasCommentsError ? (
              <div className="py-4 text-center">
                <p className="text-red-500">Erro ao carregar comentários.</p>
                <button
                  type="button"
                  className="mt-2 rounded-md border px-4 py-2"
                  onClick={() => void commentsQuery.refetch()}
                >
                  Tentar novamente
                </button>
              </div>
            ) : comments.length === 0 ? (
              <p className="py-4 text-center text-muted-foreground">
                Nenhum comentário ainda.
              </p>
            ) : (
              <div>
                {comments.map((comment) => (
                  <Comment key={comment.id} comment={comment} />
                ))}
                {commentsQuery.hasNextPage && (
                  <button
                    type="button"
                    className="mt-4 w-full rounded-md border px-4 py-2 disabled:opacity-50"
                    disabled={commentsQuery.isFetchingNextPage}
                    onClick={() => void commentsQuery.fetchNextPage()}
                  >
                    {commentsQuery.isFetchingNextPage
                      ? "Carregando..."
                      : "Carregar mais comentários"}
                  </button>
                )}
              </div>
            )}
          </section>
        </div>
      )}
    </main>
  );
}
