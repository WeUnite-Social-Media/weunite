package com.weunite.api.service;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;

import com.weunite.api.common.exception.UnauthorizedException;
import com.weunite.api.common.response.ResponseDTO;
import com.weunite.api.common.storage.service.CloudinaryService;
import com.weunite.api.notifications.domain.NotificationType;
import com.weunite.api.notifications.service.NotificationService;
import com.weunite.api.posts.domain.Comment;
import com.weunite.api.posts.domain.Post;
import com.weunite.api.posts.dto.CommentDTO;
import com.weunite.api.posts.dto.CommentRequestDTO;
import com.weunite.api.posts.dto.PostDTO;
import com.weunite.api.posts.exception.CommentNotFoundException;
import com.weunite.api.posts.exception.PostNotFoundException;
import com.weunite.api.posts.mapper.CommentMapper;
import com.weunite.api.posts.repository.CommentRepository;
import com.weunite.api.posts.repository.LikeRepository;
import com.weunite.api.posts.repository.PostRepository;
import com.weunite.api.posts.service.CommentService;
import com.weunite.api.users.domain.User;
import com.weunite.api.users.dto.UserDTO;
import com.weunite.api.users.exception.UserNotFoundException;
import com.weunite.api.users.repository.UserRepository;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.data.domain.PageImpl;
import org.springframework.data.domain.PageRequest;
import org.springframework.web.multipart.MultipartFile;

@ExtendWith(MockitoExtension.class)
public class CommentServiceTest {

  @Mock private UserRepository userRepository;

  @Mock private CommentRepository commentRepository;

  @Mock private PostRepository postRepository;

  @Mock private CommentMapper commentMapper;

  @Mock private CloudinaryService cloudinaryService;

  @Mock private NotificationService notificationService;

  @Mock private LikeRepository likeRepository;

  @InjectMocks private CommentService commentService;

  // CREATE COMMENT TESTS

  @Test
  @DisplayName("Should create comment successfully when user and post exist")
  void createCommentSuccess() {
    Long userId = 1L;
    Long postId = 1L;
    CommentRequestDTO commentRequest = new CommentRequestDTO("This is a test comment", null);

    User mockUser = new User();
    mockUser.setId(userId);
    mockUser.setUsername("testuser");

    User postOwner = new User();
    postOwner.setId(2L);
    postOwner.setUsername("postowner");

    Post mockPost = new Post();
    mockPost.setId(postId);
    mockPost.setText("Test post");
    mockPost.setUser(postOwner);

    Comment createdComment =
        new Comment(mockUser, mockPost, commentRequest.text(), commentRequest.image());
    createdComment.setId(1L);
    createdComment.setCreatedAt(Instant.now());

    UserDTO userDTO =
        new UserDTO(
            "1",
            "Test User",
            "testuser",
            "basic",
            "Bio",
            "test@example.com",
            null,
            null,
            false,
            Instant.now(),
            null);

    PostDTO postDTO =
        new PostDTO(
            "1",
            "Test post",
            null,
            null,
            new ArrayList<>(),
            new ArrayList<>(),
            new ArrayList<>(),
            Instant.now(),
            null,
            userDTO,
            null,
            null);

    CommentDTO commentDTO =
        new CommentDTO(
            "1",
            userDTO,
            postDTO,
            "This is a test comment",
            null,
            null,
            new ArrayList<>(),
            Instant.now(),
            null,
            null,
            null);

    ResponseDTO<CommentDTO> expectedResponse =
        new ResponseDTO<>("Coment\u00E1rio criado com sucesso!", commentDTO);

    when(userRepository.findById(userId)).thenReturn(Optional.of(mockUser));
    when(postRepository.findByIdAndDeletedFalse(postId)).thenReturn(Optional.of(mockPost));
    when(commentRepository.save(any(Comment.class))).thenReturn(createdComment);
    when(commentMapper.toResponseDTO(eq("Coment\u00E1rio criado com sucesso!"), any(Comment.class)))
        .thenReturn(expectedResponse);

    ResponseDTO<CommentDTO> result = commentService.createComment(userId, postId, commentRequest);

    assertNotNull(result);
    assertEquals("Coment\u00E1rio criado com sucesso!", result.message());
    assertNotNull(result.data());
    assertEquals("This is a test comment", result.data().text());

    verify(userRepository).findById(userId);
    verify(postRepository).findByIdAndDeletedFalse(postId);
    verify(commentRepository).save(any(Comment.class));
    verify(commentMapper)
        .toResponseDTO(eq("Coment\u00E1rio criado com sucesso!"), any(Comment.class));
    verify(notificationService)
        .createNotification(
            eq(postOwner.getId()), eq(NotificationType.POST_COMMENT), eq(userId), any(), isNull());
  }

  @Test
  @DisplayName(
      "Should throw UserNotFoundException when user does not exist during comment creation")
  void createCommentWithNonExistentUser() {
    Long userId = 999L;
    Long postId = 1L;
    CommentRequestDTO commentRequest = new CommentRequestDTO("This is a test comment", null);

    when(userRepository.findById(userId)).thenReturn(Optional.empty());

    UserNotFoundException exception =
        assertThrows(
            UserNotFoundException.class,
            () -> commentService.createComment(userId, postId, commentRequest));

    assertNotNull(exception);
    verify(userRepository).findById(userId);
    verifyNoInteractions(postRepository, commentRepository, commentMapper);
  }

  @Test
  @DisplayName(
      "Should throw PostNotFoundException when post does not exist during comment creation")
  void createCommentWithNonExistentPost() {
    Long userId = 1L;
    Long postId = 999L;
    CommentRequestDTO commentRequest = new CommentRequestDTO("This is a test comment", null);

    User mockUser = new User();
    mockUser.setId(userId);
    mockUser.setUsername("testuser");

    when(userRepository.findById(userId)).thenReturn(Optional.of(mockUser));
    when(postRepository.findByIdAndDeletedFalse(postId)).thenReturn(Optional.empty());

    PostNotFoundException exception =
        assertThrows(
            PostNotFoundException.class,
            () -> commentService.createComment(userId, postId, commentRequest));

    assertNotNull(exception);
    verify(userRepository).findById(userId);
    verify(postRepository).findByIdAndDeletedFalse(postId);
    verifyNoInteractions(commentRepository, commentMapper);
  }

  // UPDATE COMMENT TESTS

  @Test
  @DisplayName("Should update comment successfully when user is owner")
  void updateCommentSuccess() {
    Long userId = 1L;
    Long commentId = 1L;
    CommentRequestDTO updatedCommentRequest = new CommentRequestDTO("Updated comment text", null);
    MultipartFile image = mock(MultipartFile.class);

    User mockUser = new User();
    mockUser.setId(userId);
    mockUser.setUsername("testuser");

    Comment existingComment = new Comment();
    existingComment.setId(commentId);
    existingComment.setUser(mockUser);
    existingComment.setText("Original comment text");

    UserDTO userDTO =
        new UserDTO(
            "1",
            "Test User",
            "testuser",
            "basic",
            "Bio",
            "test@example.com",
            null,
            null,
            false,
            Instant.now(),
            null);

    CommentDTO updatedCommentDTO =
        new CommentDTO(
            "1",
            userDTO,
            null,
            "Updated comment text",
            null,
            null,
            new ArrayList<>(),
            Instant.now(),
            Instant.now(),
            null,
            null);

    ResponseDTO<CommentDTO> expectedResponse =
        new ResponseDTO<>("Coment\u00E1rio atualizado com sucesso!", updatedCommentDTO);

    when(commentRepository.findByIdAndDeletedFalse(commentId))
        .thenReturn(Optional.of(existingComment));
    when(commentRepository.save(existingComment)).thenReturn(existingComment);
    when(commentMapper.toResponseDTO(
            eq("Coment\u00E1rio atualizado com sucesso!"), eq(existingComment)))
        .thenReturn(expectedResponse);

    ResponseDTO<CommentDTO> result =
        commentService.updateComment(userId, commentId, updatedCommentRequest, image);

    assertNotNull(result);
    assertEquals("Coment\u00E1rio atualizado com sucesso!", result.message());
    assertNotNull(result.data());

    verify(commentRepository).findByIdAndDeletedFalse(commentId);
    verify(commentRepository).save(existingComment);
    verify(commentMapper)
        .toResponseDTO(eq("Coment\u00E1rio atualizado com sucesso!"), eq(existingComment));
  }

  @Test
  @DisplayName("Should throw CommentNotFoundException when comment does not exist during update")
  void updateCommentWithNonExistentComment() {
    Long userId = 1L;
    Long commentId = 999L;
    CommentRequestDTO updatedCommentRequest = new CommentRequestDTO("Updated comment text", null);

    when(commentRepository.findByIdAndDeletedFalse(commentId)).thenReturn(Optional.empty());

    CommentNotFoundException exception =
        assertThrows(
            CommentNotFoundException.class,
            () -> commentService.updateComment(userId, commentId, updatedCommentRequest, null));

    assertNotNull(exception);
    verify(commentRepository).findByIdAndDeletedFalse(commentId);
    verifyNoInteractions(commentMapper);
  }

  @Test
  @DisplayName("Should throw UnauthorizedException when user is not the owner during update")
  void updateCommentWithUnauthorizedUser() {
    Long userId = 1L;
    Long ownerId = 2L;
    Long commentId = 1L;
    CommentRequestDTO updatedCommentRequest = new CommentRequestDTO("Updated comment text", null);

    User commentOwner = new User();
    commentOwner.setId(ownerId);
    commentOwner.setUsername("owner");

    Comment existingComment = new Comment();
    existingComment.setId(commentId);
    existingComment.setUser(commentOwner);

    when(commentRepository.findByIdAndDeletedFalse(commentId))
        .thenReturn(Optional.of(existingComment));

    UnauthorizedException exception =
        assertThrows(
            UnauthorizedException.class,
            () -> commentService.updateComment(userId, commentId, updatedCommentRequest, null));

    assertEquals(
        "Voc\u00EA precisa estar logado para atualizar este coment\u00E1rio",
        exception.getMessage());
    verify(commentRepository).findByIdAndDeletedFalse(commentId);
    verify(commentRepository, never()).save(any());
    verifyNoInteractions(commentMapper);
  }

  // DELETE COMMENT TESTS

  @Test
  @DisplayName("Should soft delete comment successfully when user is owner")
  void deleteCommentSuccess() {
    Long userId = 1L;
    Long commentId = 1L;

    User mockUser = new User();
    mockUser.setId(userId);
    mockUser.setUsername("testuser");

    Comment existingComment = new Comment();
    existingComment.setId(commentId);
    existingComment.setUser(mockUser);
    existingComment.setText("Comment to be deleted");

    UserDTO userDTO =
        new UserDTO(
            "1",
            "Test User",
            "testuser",
            "basic",
            "Bio",
            "test@example.com",
            null,
            null,
            false,
            Instant.now(),
            null);

    CommentDTO deletedCommentDTO =
        new CommentDTO(
            "1",
            userDTO,
            null,
            "Comment to be deleted",
            null,
            null,
            new ArrayList<>(),
            Instant.now(),
            null,
            null,
            null);

    ResponseDTO<CommentDTO> expectedResponse =
        new ResponseDTO<>("Coment\u00E1rio exclu\u00EDdo com sucesso", deletedCommentDTO);

    when(commentRepository.findByIdAndDeletedFalse(commentId))
        .thenReturn(Optional.of(existingComment));
    when(commentMapper.toResponseDTO(
            eq("Coment\u00E1rio exclu\u00EDdo com sucesso"), eq(existingComment)))
        .thenReturn(expectedResponse);

    ResponseDTO<CommentDTO> result = commentService.deleteComment(userId, commentId);

    assertNotNull(result);
    assertEquals("Coment\u00E1rio exclu\u00EDdo com sucesso", result.message());
    assertNotNull(result.data());

    assertTrue(existingComment.isDeleted());
    verify(commentRepository).findByIdAndDeletedFalse(commentId);
    verify(commentRepository, never()).save(any());
    verify(commentRepository, never()).delete(any());
    verify(commentMapper)
        .toResponseDTO(eq("Coment\u00E1rio exclu\u00EDdo com sucesso"), eq(existingComment));
  }

  @Test
  @DisplayName("Should throw CommentNotFoundException when comment does not exist during deletion")
  void deleteCommentWithNonExistentComment() {
    Long userId = 1L;
    Long commentId = 999L;

    when(commentRepository.findByIdAndDeletedFalse(commentId)).thenReturn(Optional.empty());

    CommentNotFoundException exception =
        assertThrows(
            CommentNotFoundException.class, () -> commentService.deleteComment(userId, commentId));

    assertNotNull(exception);
    verify(commentRepository).findByIdAndDeletedFalse(commentId);
    verify(commentRepository, never()).delete(any());
    verifyNoInteractions(commentMapper);
  }

  @Test
  @DisplayName("Should throw UnauthorizedException when user is not the owner during deletion")
  void deleteCommentWithUnauthorizedUser() {
    Long userId = 1L;
    Long ownerId = 2L;
    Long commentId = 1L;

    User commentOwner = new User();
    commentOwner.setId(ownerId);
    commentOwner.setUsername("owner");

    Comment existingComment = new Comment();
    existingComment.setId(commentId);
    existingComment.setUser(commentOwner);

    when(commentRepository.findByIdAndDeletedFalse(commentId))
        .thenReturn(Optional.of(existingComment));

    UnauthorizedException exception =
        assertThrows(
            UnauthorizedException.class, () -> commentService.deleteComment(userId, commentId));

    assertEquals(
        "Voc\u00EA precisa estar logado para deletar esse coment\u00E1rio!",
        exception.getMessage());
    verify(commentRepository).findByIdAndDeletedFalse(commentId);
    verify(commentRepository, never()).delete(any());
    verifyNoInteractions(commentMapper);
  }

  // GET COMMENTS TESTS

  @Test
  @DisplayName("Should get comments by post successfully when post exists")
  void getCommentsByPostSuccess() {
    Long postId = 1L;
    List<Comment> mockComments = new ArrayList<>();
    List<CommentDTO> expectedCommentDTOs = new ArrayList<>();

    when(postRepository.existsByIdAndDeletedFalse(postId)).thenReturn(true);
    when(commentRepository.findByPostIdAndDeletedFalse(postId, PageRequest.of(0, 10)))
        .thenReturn(new PageImpl<>(mockComments));
    when(commentMapper.mapCommentsToList(mockComments)).thenReturn(expectedCommentDTOs);

    List<CommentDTO> result = commentService.getCommentsByPost(postId, null, 0, 10);

    assertNotNull(result);
    assertEquals(expectedCommentDTOs, result);

    verify(postRepository).existsByIdAndDeletedFalse(postId);
    verify(commentRepository).findByPostIdAndDeletedFalse(postId, PageRequest.of(0, 10));
    verify(commentMapper).mapCommentsToList(mockComments);
  }

  @Test
  @DisplayName("Should add likesCount and likedByViewer with grouped queries, not one per comment")
  void getCommentsByPostAddsLikeSummaryInBatch() {
    Long postId = 1L;
    Long viewerId = 7L;
    List<Comment> mockComments = new ArrayList<>();
    CommentDTO first =
        new CommentDTO("10", null, null, "a", null, null, List.of(), null, null, null, null);
    CommentDTO second =
        new CommentDTO("11", null, null, "b", null, null, List.of(), null, null, null, null);

    when(postRepository.existsByIdAndDeletedFalse(postId)).thenReturn(true);
    when(commentRepository.findByPostIdAndDeletedFalse(postId, PageRequest.of(0, 10)))
        .thenReturn(new PageImpl<>(mockComments));
    when(commentMapper.mapCommentsToList(mockComments)).thenReturn(List.of(first, second));
    LikeRepository.CommentLikeCount count = mock(LikeRepository.CommentLikeCount.class);
    when(count.getCommentId()).thenReturn(10L);
    when(count.getLikes()).thenReturn(3L);
    when(likeRepository.countLikesByCommentIds(List.of(10L, 11L))).thenReturn(List.of(count));
    when(likeRepository.findLikedCommentIds(viewerId, List.of(10L, 11L))).thenReturn(List.of(10L));

    List<CommentDTO> result = commentService.getCommentsByPost(postId, viewerId, 0, 10);

    assertEquals(3L, result.get(0).likesCount());
    assertTrue(result.get(0).likedByViewer());
    assertEquals(0L, result.get(1).likesCount());
    assertFalse(result.get(1).likedByViewer());
    verify(likeRepository, times(1)).countLikesByCommentIds(any());
    verify(likeRepository, times(1)).findLikedCommentIds(any(), any());
  }

  @Test
  @DisplayName(
      "Should report likedByViewer false for anonymous callers without querying viewer likes")
  void getCommentsByPostAnonymousViewer() {
    Long postId = 1L;
    List<Comment> mockComments = new ArrayList<>();
    CommentDTO first =
        new CommentDTO("10", null, null, "a", null, null, List.of(), null, null, null, null);

    when(postRepository.existsByIdAndDeletedFalse(postId)).thenReturn(true);
    when(commentRepository.findByPostIdAndDeletedFalse(postId, PageRequest.of(0, 10)))
        .thenReturn(new PageImpl<>(mockComments));
    when(commentMapper.mapCommentsToList(mockComments)).thenReturn(List.of(first));
    when(likeRepository.countLikesByCommentIds(List.of(10L))).thenReturn(List.of());

    List<CommentDTO> result = commentService.getCommentsByPost(postId, null, 0, 10);

    assertEquals(0L, result.get(0).likesCount());
    assertFalse(result.get(0).likedByViewer());
    verify(likeRepository, never()).findLikedCommentIds(any(), any());
  }

  @Test
  @DisplayName("Should clamp invalid pagination parameters when listing comments by post")
  void getCommentsByPostClampsInvalidPagination() {
    Long postId = 1L;
    List<Comment> mockComments = new ArrayList<>();
    List<CommentDTO> expectedCommentDTOs = new ArrayList<>();

    when(postRepository.existsByIdAndDeletedFalse(postId)).thenReturn(true);
    when(commentRepository.findByPostIdAndDeletedFalse(postId, PageRequest.of(0, 100)))
        .thenReturn(new PageImpl<>(mockComments));
    when(commentMapper.mapCommentsToList(mockComments)).thenReturn(expectedCommentDTOs);

    List<CommentDTO> result = commentService.getCommentsByPost(postId, null, -1, 500);

    assertNotNull(result);
    assertEquals(expectedCommentDTOs, result);

    verify(commentRepository).findByPostIdAndDeletedFalse(postId, PageRequest.of(0, 100));
  }

  @Test
  @DisplayName("Should throw PostNotFoundException when post does not exist")
  void getCommentsByPostWithNonExistentPost() {
    Long postId = 999L;

    when(postRepository.existsByIdAndDeletedFalse(postId)).thenReturn(false);

    PostNotFoundException exception =
        assertThrows(
            PostNotFoundException.class,
            () -> commentService.getCommentsByPost(postId, null, 0, 10));

    assertNotNull(exception);
    verify(postRepository).existsByIdAndDeletedFalse(postId);
    verifyNoInteractions(commentRepository, commentMapper);
  }

  @Test
  @DisplayName("Should get comments by user successfully when user exists")
  void getCommentsByUserSuccess() {
    Long userId = 1L;
    List<Comment> mockComments = new ArrayList<>();
    List<CommentDTO> expectedCommentDTOs = new ArrayList<>();

    when(userRepository.existsById(userId)).thenReturn(true);
    when(commentRepository.findByUserIdAndDeletedFalse(userId, PageRequest.of(0, 10)))
        .thenReturn(new PageImpl<>(mockComments));
    when(commentMapper.mapCommentsToList(mockComments)).thenReturn(expectedCommentDTOs);

    List<CommentDTO> result = commentService.getCommentsByUser(userId, null, 0, 10);

    assertNotNull(result);
    assertEquals(expectedCommentDTOs, result);

    verify(userRepository).existsById(userId);
    verify(commentRepository).findByUserIdAndDeletedFalse(userId, PageRequest.of(0, 10));
    verify(commentMapper).mapCommentsToList(mockComments);
  }

  @Test
  @DisplayName("Should throw UserNotFoundException when user does not exist during get comments")
  void getCommentsByUserWithNonExistentUser() {
    Long userId = 999L;

    when(userRepository.existsById(userId)).thenReturn(false);

    UserNotFoundException exception =
        assertThrows(
            UserNotFoundException.class,
            () -> commentService.getCommentsByUser(userId, null, 0, 10));

    assertNotNull(exception);
    verify(userRepository).existsById(userId);
    verifyNoInteractions(commentRepository, commentMapper);
  }

  @Test
  @DisplayName("Should not return a soft-deleted comment from the public detail endpoint")
  void getCommentByIdHidesDeletedComment() {
    Long commentId = 77L;
    when(commentRepository.findByIdAndDeletedFalse(commentId)).thenReturn(Optional.empty());

    assertThrows(CommentNotFoundException.class, () -> commentService.getCommentById(commentId));

    verifyNoInteractions(commentMapper);
  }
}
