package com.weunite.api.posts.dto;

import com.weunite.api.users.dto.UserDTO;
import java.time.Instant;
import java.util.List;

public record CommentDTO(
    String id,
    UserDTO user,
    PostDTO post,
    String text,
    String imageUrl,
    CommentDTO parentComment,
    List<CommentDTO> comments,
    Instant createdAt,
    Instant updatedAt,
    Long likesCount,
    Boolean likedByViewer) {

  /**
   * Copy carrying the like summary. Only the comment listing endpoints fill it (in batch); every
   * other response leaves both fields null, which Jackson omits.
   */
  public CommentDTO withLikes(long likesCount, boolean likedByViewer) {
    return new CommentDTO(
        id,
        user,
        post,
        text,
        imageUrl,
        parentComment,
        comments,
        createdAt,
        updatedAt,
        likesCount,
        likedByViewer);
  }
}
