package com.weunite.api.posts.repository;

import java.time.Instant;

public interface FeedPostSummaryProjection {

  Long getPostId();

  String getText();

  String getImageUrl();

  /** `post.media_type` as stored (IMAGE, VIDEO), or null for text-only posts. */
  String getMediaType();

  Instant getCreatedAt();

  Instant getUpdatedAt();

  Long getUserId();

  String getAuthorName();

  String getUsername();

  String getUserProfileImg();

  Long getLikesCount();

  Long getCommentsCount();

  Boolean getLikedByViewer();

  Long getRepostedByUserId();

  String getRepostedByName();

  String getRepostedByUsername();

  String getRepostedByProfileImg();

  Instant getRepostedAt();
}
