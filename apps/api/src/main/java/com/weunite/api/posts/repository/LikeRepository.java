package com.weunite.api.posts.repository;

import com.weunite.api.posts.domain.Comment;
import com.weunite.api.posts.domain.Like;
import com.weunite.api.posts.domain.Post;
import com.weunite.api.users.domain.User;
import java.util.Collection;
import java.util.List;
import java.util.Optional;
import java.util.Set;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.EntityGraph;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface LikeRepository extends JpaRepository<Like, Long> {

  @EntityGraph(attributePaths = {"user", "post", "post.user"})
  Optional<Like> findByUserAndPost(User user, Post post);

  @EntityGraph(attributePaths = {"user", "comment", "comment.user"})
  Optional<Like> findByUserAndComment(User user, Comment comment);

  @EntityGraph(attributePaths = {"user", "post", "post.user", "comment", "comment.user"})
  Set<Like> findByUser(User user);

  @EntityGraph(attributePaths = {"user", "post", "post.user", "comment", "comment.user"})
  Page<Like> findByUser(User user, Pageable pageable);

  @EntityGraph(attributePaths = {"user", "comment", "comment.user"})
  Set<Like> findByComment(Comment comment);

  void deleteByPostId(Long postId);

  /** Number of likes per comment id, for the given comments only (one grouped query). */
  @Query(
      "SELECT l.comment.id AS commentId, COUNT(l) AS likes FROM Like l "
          + "WHERE l.comment.id IN :commentIds GROUP BY l.comment.id")
  List<CommentLikeCount> countLikesByCommentIds(@Param("commentIds") Collection<Long> commentIds);

  /** Ids, among the given comments, that [userId] has liked. */
  @Query(
      "SELECT l.comment.id FROM Like l "
          + "WHERE l.user.id = :userId AND l.comment.id IN :commentIds")
  List<Long> findLikedCommentIds(
      @Param("userId") Long userId, @Param("commentIds") Collection<Long> commentIds);

  interface CommentLikeCount {
    Long getCommentId();

    Long getLikes();
  }
}
