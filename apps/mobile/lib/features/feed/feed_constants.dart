/// Posts/comments per page. Matches the API default (`size=10` on
/// `PostController`/`CommentController`) and apps/web's
/// `FEED_POSTS_PAGE_SIZE`/`COMMENTS_PAGE_SIZE`: a small first page renders
/// faster on mobile, and infinite scroll fetches the rest on demand.
const kFeedPageSize = 10;

/// Posts returned by a search. Search shows a single page with no infinite
/// scroll, so it keeps a larger page than [kFeedPageSize] to avoid cutting
/// results short.
const kSearchPageSize = 20;
