package com.weunite.api.posts.service;

import com.weunite.api.common.exception.UnauthorizedException;
import com.weunite.api.common.response.ResponseDTO;
import com.weunite.api.notifications.domain.NotificationType;
import com.weunite.api.notifications.service.NotificationService;
import com.weunite.api.posts.domain.Comment;
import com.weunite.api.posts.domain.Post;
import com.weunite.api.posts.dto.CommentDTO;
import com.weunite.api.posts.dto.CommentPageDTO;
import com.weunite.api.posts.dto.CommentRequestDTO;
import com.weunite.api.posts.exception.CommentNotFoundException;
import com.weunite.api.posts.exception.PostNotFoundException;
import com.weunite.api.posts.mapper.CommentMapper;
import com.weunite.api.posts.repository.CommentRepository;
import com.weunite.api.posts.repository.LikeRepository;
import com.weunite.api.posts.repository.PostRepository;
import com.weunite.api.users.domain.User;
import com.weunite.api.users.exception.UserNotFoundException;
import com.weunite.api.users.repository.UserRepository;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.multipart.MultipartFile;

@Service
public class CommentService {

  private final UserRepository userRepository;
  private final CommentRepository commentRepository;
  private final PostRepository postRepository;
  private final CommentMapper commentMapper;
  private final NotificationService notificationService;
  private final LikeRepository likeRepository;

  public CommentService(
      UserRepository userRepository,
      CommentRepository commentRepository,
      PostRepository postRepository,
      CommentMapper commentMapper,
      NotificationService notificationService,
      LikeRepository likeRepository) {
    this.userRepository = userRepository;
    this.commentRepository = commentRepository;
    this.postRepository = postRepository;
    this.commentMapper = commentMapper;
    this.notificationService = notificationService;
    this.likeRepository = likeRepository;
  }

  @Transactional
  public ResponseDTO<CommentDTO> createComment(
      Long userId, Long postId, CommentRequestDTO comment) {
    User user = userRepository.findById(userId).orElseThrow(UserNotFoundException::new);

    Post post =
        postRepository.findByIdAndDeletedFalse(postId).orElseThrow(PostNotFoundException::new);

    Comment newComment = new Comment(user, post, comment.text(), comment.image());

    commentRepository.save(newComment);
    notificationService.createNotification(
        post.getUser().getId(), NotificationType.POST_COMMENT, userId, newComment.getId(), null);

    return commentMapper.toResponseDTO("Comentário criado com sucesso!", newComment);
  }

  @Transactional(readOnly = true)
  public List<CommentDTO> getCommentsByPost(Long postId, Long viewerId, int page, int size) {
    return getCommentsPageByPost(postId, viewerId, page, size).content();
  }

  @Transactional(readOnly = true)
  public CommentPageDTO getCommentsPageByPost(Long postId, Long viewerId, int page, int size) {
    if (!postRepository.existsByIdAndDeletedFalse(postId)) {
      throw new PostNotFoundException();
    }

    Pageable pageable = pageRequest(page, size);
    Page<Comment> commentsPage = commentRepository.findByPostIdAndDeletedFalse(postId, pageable);
    List<CommentDTO> comments =
        withLikes(commentMapper.mapCommentsToList(commentsPage.getContent()), viewerId);

    return new CommentPageDTO(
        comments,
        commentsPage.getNumber(),
        commentsPage.getSize(),
        commentsPage.getTotalElements(),
        commentsPage.getTotalPages(),
        commentsPage.hasNext());
  }

  @Transactional(readOnly = true)
  public List<CommentDTO> getCommentsByUser(Long userId, Long viewerId, int page, int size) {
    if (!userRepository.existsById(userId)) {
      throw new UserNotFoundException();
    }
    List<Comment> comments =
        commentRepository.findByUserIdAndDeletedFalse(userId, pageRequest(page, size)).getContent();
    return withLikes(commentMapper.mapCommentsToList(comments), viewerId);
  }

  @Transactional(readOnly = true)
  public CommentDTO getCommentById(Long commentId) {
    Comment comment =
        commentRepository
            .findByIdAndDeletedFalse(commentId)
            .orElseThrow(CommentNotFoundException::new);

    return commentMapper.toCommentDTO(comment);
  }

  @Transactional
  public ResponseDTO<CommentDTO> updateComment(
      Long userId, Long commentId, CommentRequestDTO updatedComment, MultipartFile image) {
    Comment existingComment =
        commentRepository
            .findByIdAndDeletedFalse(commentId)
            .orElseThrow(CommentNotFoundException::new);

    if (!userId.equals(existingComment.getUser().getId())) {
      throw new UnauthorizedException("Você precisa estar logado para atualizar este comentário");
    }

    existingComment.setText(updatedComment.text());

    commentRepository.save(existingComment);

    return commentMapper.toResponseDTO("Comentário atualizado com sucesso!", existingComment);
  }

  @Transactional
  public ResponseDTO<CommentDTO> deleteComment(Long userId, Long commentId) {
    Comment comment =
        commentRepository
            .findByIdAndDeletedFalse(commentId)
            .orElseThrow(CommentNotFoundException::new);

    if (!userId.equals(comment.getUser().getId())) {
      throw new UnauthorizedException("Você precisa estar logado para deletar esse comentário!");
    }

    comment.setDeleted(true);

    return commentMapper.toResponseDTO("Comentário excluído com sucesso", comment);
  }

  /**
   * Adds likesCount/likedByViewer to a page of comments with two grouped queries, instead of one
   * request per comment. [viewerId] is null for anonymous callers (likedByViewer false).
   */
  private List<CommentDTO> withLikes(List<CommentDTO> comments, Long viewerId) {
    if (comments.isEmpty()) {
      return comments;
    }
    List<Long> ids = comments.stream().map(comment -> Long.valueOf(comment.id())).toList();

    Map<Long, Long> counts = new HashMap<>();
    for (LikeRepository.CommentLikeCount row : likeRepository.countLikesByCommentIds(ids)) {
      counts.put(row.getCommentId(), row.getLikes());
    }
    Set<Long> liked =
        viewerId == null
            ? Set.of()
            : new HashSet<>(likeRepository.findLikedCommentIds(viewerId, ids));

    return comments.stream()
        .map(
            comment -> {
              Long id = Long.valueOf(comment.id());
              return comment.withLikes(counts.getOrDefault(id, 0L), liked.contains(id));
            })
        .toList();
  }

  private Pageable pageRequest(int page, int size) {
    int safePage = Math.max(page, 0);
    int safeSize = Math.min(Math.max(size, 1), 100);
    return PageRequest.of(safePage, safeSize);
  }
}
