package com.weunite.api.service;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;

import com.weunite.api.common.exception.BusinessRuleException;
import com.weunite.api.common.exception.ForbiddenException;
import com.weunite.api.common.response.ResponseDTO;
import com.weunite.api.common.storage.service.CloudinaryService;
import com.weunite.api.posts.domain.Post;
import com.weunite.api.posts.domain.PostMediaType;
import com.weunite.api.posts.dto.FeedPostSummaryDTO;
import com.weunite.api.posts.dto.PostDTO;
import com.weunite.api.posts.dto.PostRequestDTO;
import com.weunite.api.posts.exception.PostNotFoundException;
import com.weunite.api.posts.mapper.PostMapper;
import com.weunite.api.posts.repository.FeedPostSummaryProjection;
import com.weunite.api.posts.repository.LikeRepository;
import com.weunite.api.posts.repository.PostRepository;
import com.weunite.api.posts.repository.RepostRepository;
import com.weunite.api.posts.service.PostService;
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
import org.springframework.web.multipart.MultipartFile;

@ExtendWith(MockitoExtension.class)
public class PostServiceTest {

  @Mock private UserRepository userRepository;

  @Mock private PostRepository postRepository;

  @Mock private LikeRepository likeRepository;

  @Mock private RepostRepository repostRepository;

  @Mock private PostMapper postMapper;

  @Mock private CloudinaryService cloudinaryService;

  @InjectMocks private PostService postService;

  // CREATE POST TESTS

  @Test
  @DisplayName("Should create a post with image successfully")
  void createPostWithImageSuccessfully() {
    Long userId = 1L;
    PostRequestDTO postRequest = new PostRequestDTO("This is a test post");
    MultipartFile image = mock(MultipartFile.class);

    User mockUser = new User();
    mockUser.setId(userId);
    mockUser.setUsername("testuser");

    Post createdPost = new Post(mockUser, postRequest.text(), "http://image.url/test.jpg");
    createdPost.setId(1L);
    createdPost.setCreatedAt(Instant.now());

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
            "This is a test post",
            "http://image.url/test.jpg",
            PostMediaType.IMAGE,
            new ArrayList<>(),
            new ArrayList<>(),
            new ArrayList<>(),
            Instant.now(),
            null,
            userDTO,
            null,
            null);

    ResponseDTO<PostDTO> expectedResponse =
        new ResponseDTO<>("Publicação criada com sucesso!", postDTO);

    when(userRepository.findById(userId)).thenReturn(Optional.of(mockUser));
    when(image.isEmpty()).thenReturn(false);
    when(image.getContentType()).thenReturn("image/jpeg");
    when(cloudinaryService.uploadPost(image, userId)).thenReturn("http://image.url/test.jpg");
    when(postRepository.save(any(Post.class))).thenReturn(createdPost);
    when(postMapper.toResponseDTO(eq("Publicação criada com sucesso!"), any(Post.class)))
        .thenReturn(expectedResponse);

    ResponseDTO<PostDTO> result = postService.createPost(userId, postRequest, image);

    assertNotNull(result);
    assertEquals("Publicação criada com sucesso!", result.message());
    assertNotNull(result.data());
    assertEquals("This is a test post", result.data().text());
    assertEquals("http://image.url/test.jpg", result.data().imageUrl());

    verify(userRepository).findById(userId);
    verify(image).isEmpty();
    verify(cloudinaryService).uploadPost(image, userId);
    verify(postRepository).save(any(Post.class));
    verify(postMapper).toResponseDTO(eq("Publicação criada com sucesso!"), any(Post.class));
  }

  @Test
  @DisplayName("Should reject post attachments that are neither an image nor a video")
  void createPostRejectsUnsupportedAttachment() {
    Long userId = 1L;
    PostRequestDTO postRequest = new PostRequestDTO("Post with a document");
    User mockUser = new User();
    mockUser.setId(userId);
    when(userRepository.findById(userId)).thenReturn(Optional.of(mockUser));

    for (String type : new String[] {"application/pdf", "image/svg+xml", "text/html", null}) {
      MultipartFile file = mock(MultipartFile.class);
      when(file.isEmpty()).thenReturn(false);
      when(file.getContentType()).thenReturn(type);

      assertThrows(
          BusinessRuleException.class, () -> postService.createPost(userId, postRequest, file));
    }

    verifyNoInteractions(cloudinaryService);
    verify(postRepository, never()).save(any(Post.class));
  }

  @Test
  @DisplayName("Should accept video attachments and keep the media type")
  void createPostAcceptsVideoAttachment() {
    Long userId = 1L;
    PostRequestDTO postRequest = new PostRequestDTO("Post with a video");
    User mockUser = new User();
    mockUser.setId(userId);
    MultipartFile video = mock(MultipartFile.class);
    when(userRepository.findById(userId)).thenReturn(Optional.of(mockUser));
    when(video.isEmpty()).thenReturn(false);
    when(video.getContentType()).thenReturn("video/mp4; codecs=avc1");
    when(cloudinaryService.uploadPost(video, userId)).thenReturn("http://video.url/clip.mp4");

    postService.createPost(userId, postRequest, video);

    verify(postRepository)
        .save(
            argThat(
                (Post saved) ->
                    saved.getMediaType() == PostMediaType.VIDEO
                        && "http://video.url/clip.mp4".equals(saved.getImageUrl())));
  }

  @Test
  @DisplayName("Should create a post without image successfully")
  void createPostWithoutImageSuccessfully() {
    Long userId = 1L;
    PostRequestDTO postRequest = new PostRequestDTO("This is a test post without image");

    User mockUser = new User();
    mockUser.setId(userId);
    mockUser.setUsername("testuser");

    Post createdPost = new Post(mockUser, postRequest.text(), null);
    createdPost.setId(1L);
    createdPost.setCreatedAt(Instant.now());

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
            "This is a test post without image",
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

    ResponseDTO<PostDTO> expectedResponse =
        new ResponseDTO<>("Publicação criada com sucesso!", postDTO);

    when(userRepository.findById(userId)).thenReturn(Optional.of(mockUser));
    when(postRepository.save(any(Post.class))).thenReturn(createdPost);
    when(postMapper.toResponseDTO(eq("Publicação criada com sucesso!"), any(Post.class)))
        .thenReturn(expectedResponse);

    ResponseDTO<PostDTO> result = postService.createPost(userId, postRequest, null);

    assertNotNull(result);
    assertEquals("Publicação criada com sucesso!", result.message());
    assertNotNull(result.data());
    assertEquals("This is a test post without image", result.data().text());
    assertNull(result.data().imageUrl());

    verify(userRepository).findById(userId);
    verify(postRepository).save(any(Post.class));
    verify(postMapper).toResponseDTO(eq("Publicação criada com sucesso!"), any(Post.class));
    verifyNoInteractions(cloudinaryService);
  }

  @Test
  @DisplayName("Should throw UserNotFoundException when user does not exist during post creation")
  void createPostWithNonExistentUser() {
    Long userId = 999L;
    PostRequestDTO postRequest = new PostRequestDTO("This is a test post");

    when(userRepository.findById(userId)).thenReturn(Optional.empty());

    UserNotFoundException exception =
        assertThrows(
            UserNotFoundException.class, () -> postService.createPost(userId, postRequest, null));

    assertNotNull(exception);
    verify(userRepository).findById(userId);
    verifyNoInteractions(postRepository, postMapper, cloudinaryService);
  }

  // UPDATE POST TESTS

  @Test
  @DisplayName("Should update post successfully when user is owner and data is valid")
  void updatePostSuccess() {
    Long userId = 1L;
    Long postId = 1L;
    PostRequestDTO updatedPostRequest = new PostRequestDTO("Updated post text");
    MultipartFile image = mock(MultipartFile.class);

    User mockUser = new User();
    mockUser.setId(userId);
    mockUser.setUsername("testuser");

    Post existingPost = new Post();
    existingPost.setId(postId);
    existingPost.setUser(mockUser);
    existingPost.setText("Original post text");
    existingPost.setImageUrl("http://old-image.url");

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

    PostDTO updatedPostDTO =
        new PostDTO(
            "1",
            "Updated post text",
            "http://new-image.url",
            PostMediaType.IMAGE,
            new ArrayList<>(),
            new ArrayList<>(),
            new ArrayList<>(),
            Instant.now(),
            Instant.now(),
            userDTO,
            null,
            null);

    ResponseDTO<PostDTO> expectedResponse =
        new ResponseDTO<>("Publicação atualizada com sucesso!", updatedPostDTO);

    when(postRepository.findByIdAndDeletedFalse(postId)).thenReturn(Optional.of(existingPost));
    when(image.isEmpty()).thenReturn(false);
    when(image.getContentType()).thenReturn("image/jpeg");
    when(cloudinaryService.uploadPost(image, userId)).thenReturn("http://new-image.url");
    when(postRepository.save(existingPost)).thenReturn(existingPost);
    when(postMapper.toResponseDTO(eq("Publicação atualizada com sucesso!"), eq(existingPost)))
        .thenReturn(expectedResponse);

    ResponseDTO<PostDTO> result = postService.updatePost(userId, postId, updatedPostRequest, image);

    assertNotNull(result);
    assertEquals("Publicação atualizada com sucesso!", result.message());
    assertNotNull(result.data());

    verify(postRepository).findByIdAndDeletedFalse(postId);
    verify(image).isEmpty();
    verify(cloudinaryService).uploadPost(image, userId);
    verify(postRepository).save(existingPost);
    verify(postMapper).toResponseDTO(eq("Publicação atualizada com sucesso!"), eq(existingPost));
  }

  @Test
  @DisplayName("Should throw PostNotFoundException when post does not exist during update")
  void updatePostWithNonExistentPost() {
    Long userId = 1L;
    Long postId = 999L;
    PostRequestDTO updatedPostRequest = new PostRequestDTO("Updated post text");

    when(postRepository.findByIdAndDeletedFalse(postId)).thenReturn(Optional.empty());

    PostNotFoundException exception =
        assertThrows(
            PostNotFoundException.class,
            () -> postService.updatePost(userId, postId, updatedPostRequest, null));

    assertNotNull(exception);
    verify(postRepository).findByIdAndDeletedFalse(postId);
    verifyNoInteractions(postMapper, cloudinaryService);
  }

  @Test
  @DisplayName("Should throw ForbiddenException when user is not the owner during update")
  void updatePostWithUnauthorizedUser() {
    Long userId = 1L;
    Long ownerId = 2L;
    Long postId = 1L;
    PostRequestDTO updatedPostRequest = new PostRequestDTO("Updated post text");

    User postOwner = new User();
    postOwner.setId(ownerId);
    postOwner.setUsername("owner");

    Post existingPost = new Post();
    existingPost.setId(postId);
    existingPost.setUser(postOwner);

    when(postRepository.findByIdAndDeletedFalse(postId)).thenReturn(Optional.of(existingPost));

    ForbiddenException exception =
        assertThrows(
            ForbiddenException.class,
            () -> postService.updatePost(userId, postId, updatedPostRequest, null));

    assertEquals("Você não tem permissão para atualizar esta publicação", exception.getMessage());
    verify(postRepository).findByIdAndDeletedFalse(postId);
    verifyNoInteractions(postMapper, cloudinaryService);
  }

  // DELETE POST TESTS

  @Test
  @DisplayName("Should soft delete post successfully when user is owner")
  void deletePostSuccess() {
    Long userId = 1L;
    Long postId = 1L;

    User mockUser = new User();
    mockUser.setId(userId);
    mockUser.setUsername("testuser");

    Post existingPost = new Post();
    existingPost.setId(postId);
    existingPost.setUser(mockUser);
    existingPost.setText("Post to be deleted");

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

    PostDTO deletedPostDTO =
        new PostDTO(
            "1",
            "Post to be deleted",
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

    ResponseDTO<PostDTO> expectedResponse =
        new ResponseDTO<>("Publicação excluída com sucesso", deletedPostDTO);

    when(postRepository.findByIdAndDeletedFalse(postId)).thenReturn(Optional.of(existingPost));
    when(postMapper.toResponseDTO(eq("Publicação excluída com sucesso"), eq(existingPost)))
        .thenReturn(expectedResponse);

    ResponseDTO<PostDTO> result = postService.deletePost(userId, postId);

    assertNotNull(result);
    assertEquals("Publicação excluída com sucesso", result.message());
    assertNotNull(result.data());

    assertTrue(existingPost.isDeleted());
    verify(postRepository).findByIdAndDeletedFalse(postId);
    verify(postRepository, never()).save(any());
    verifyNoInteractions(likeRepository, repostRepository);
    verify(postMapper).toResponseDTO(eq("Publicação excluída com sucesso"), eq(existingPost));
  }

  @Test
  @DisplayName("Should throw PostNotFoundException when post does not exist during deletion")
  void deletePostWithNonExistentPost() {
    Long userId = 1L;
    Long postId = 999L;

    when(postRepository.findByIdAndDeletedFalse(postId)).thenReturn(Optional.empty());

    PostNotFoundException exception =
        assertThrows(PostNotFoundException.class, () -> postService.deletePost(userId, postId));

    assertNotNull(exception);
    verify(postRepository).findByIdAndDeletedFalse(postId);
    verify(postRepository, never()).delete(any());
    verifyNoInteractions(postMapper);
  }

  @Test
  @DisplayName("Should throw ForbiddenException when user is not the owner during deletion")
  void deletePostWithUnauthorizedUser() {
    Long userId = 1L;
    Long ownerId = 2L;
    Long postId = 1L;

    User postOwner = new User();
    postOwner.setId(ownerId);
    postOwner.setUsername("owner");

    Post existingPost = new Post();
    existingPost.setId(postId);
    existingPost.setUser(postOwner);

    when(postRepository.findByIdAndDeletedFalse(postId)).thenReturn(Optional.of(existingPost));

    ForbiddenException exception =
        assertThrows(ForbiddenException.class, () -> postService.deletePost(userId, postId));

    assertEquals("Você não tem permissão para deletar essa publicação!", exception.getMessage());
    verify(postRepository).findByIdAndDeletedFalse(postId);
    verify(postRepository, never()).delete(any());
    verifyNoInteractions(postMapper);
  }

  @Test
  @DisplayName("Should merge posts and reposts ordered by newest feed timestamp")
  void getPostsMergesPostsAndReposts() {
    User author = new User();
    author.setId(1L);
    author.setUsername("author");

    User reposter = new User();
    reposter.setId(2L);
    reposter.setUsername("reposter");

    Post post = new Post();
    post.setId(1L);
    post.setUser(author);
    post.setCreatedAt(Instant.parse("2026-03-24T10:00:00Z"));

    Instant repostedAt = Instant.parse("2026-03-24T12:00:00Z");

    when(postRepository.findFeedSummaries(eq(99L), any()))
        .thenReturn(
            new PageImpl<>(
                List.of(
                    feedSummary(
                        post.getId(),
                        "Original post",
                        null,
                        post.getCreatedAt(),
                        null,
                        author.getId(),
                        author.getName(),
                        author.getUsername(),
                        author.getProfileImg(),
                        3L,
                        2L,
                        true,
                        reposter.getId(),
                        reposter.getName(),
                        reposter.getUsername(),
                        reposter.getProfileImg(),
                        repostedAt),
                    feedSummary(
                        post.getId(),
                        "Original post",
                        null,
                        post.getCreatedAt(),
                        null,
                        author.getId(),
                        author.getName(),
                        author.getUsername(),
                        author.getProfileImg(),
                        3L,
                        2L,
                        true,
                        null,
                        null,
                        null,
                        null,
                        null))));

    List<FeedPostSummaryDTO> result = postService.getPosts(99L, 0, 10);

    assertEquals(2, result.size());
    assertEquals("1", result.get(0).id());
    assertEquals(3L, result.get(0).likesCount());
    assertEquals(2L, result.get(0).commentsCount());
    assertTrue(result.get(0).likedByViewer());
    assertEquals("2", result.get(0).repostedBy().id());
    assertEquals(repostedAt, result.get(0).repostedAt());
    assertNull(result.get(1).repostedBy());
    assertNull(result.get(1).repostedAt());
    verify(postRepository).findFeedSummaries(eq(99L), any());
    verifyNoInteractions(postMapper);
  }

  private FeedPostSummaryProjection feedSummary(
      Long postId,
      String text,
      String imageUrl,
      Instant createdAt,
      Instant updatedAt,
      Long userId,
      String userName,
      String username,
      String userProfileImg,
      Long likesCount,
      Long commentsCount,
      Boolean likedByViewer,
      Long repostedByUserId,
      String repostedByName,
      String repostedByUsername,
      String repostedByProfileImg,
      Instant repostedAt) {
    return new FeedPostSummaryProjection() {
      @Override
      public Long getPostId() {
        return postId;
      }

      @Override
      public String getText() {
        return text;
      }

      @Override
      public String getImageUrl() {
        return imageUrl;
      }

      @Override
      public Instant getCreatedAt() {
        return createdAt;
      }

      @Override
      public Instant getUpdatedAt() {
        return updatedAt;
      }

      @Override
      public Long getUserId() {
        return userId;
      }

      @Override
      public String getAuthorName() {
        return userName;
      }

      @Override
      public String getUsername() {
        return username;
      }

      @Override
      public String getUserProfileImg() {
        return userProfileImg;
      }

      @Override
      public Long getLikesCount() {
        return likesCount;
      }

      @Override
      public Long getCommentsCount() {
        return commentsCount;
      }

      @Override
      public Boolean getLikedByViewer() {
        return likedByViewer;
      }

      @Override
      public Long getRepostedByUserId() {
        return repostedByUserId;
      }

      @Override
      public String getRepostedByName() {
        return repostedByName;
      }

      @Override
      public String getRepostedByUsername() {
        return repostedByUsername;
      }

      @Override
      public String getRepostedByProfileImg() {
        return repostedByProfileImg;
      }

      @Override
      public Instant getRepostedAt() {
        return repostedAt;
      }
    };
  }
}
