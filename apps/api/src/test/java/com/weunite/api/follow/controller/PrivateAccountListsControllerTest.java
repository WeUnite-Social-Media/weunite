package com.weunite.api.follow.controller;

import static org.junit.jupiter.api.Assertions.assertSame;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

import com.weunite.api.common.exception.ForbiddenException;
import com.weunite.api.common.response.ResponseDTO;
import com.weunite.api.common.security.service.AuthenticatedUserService;
import com.weunite.api.follow.dto.FollowDTO;
import com.weunite.api.follow.service.FollowService;
import com.weunite.api.follow.service.PrivateAccountGuard;
import com.weunite.api.posts.controller.LikeController;
import com.weunite.api.posts.dto.LikeDTO;
import com.weunite.api.posts.service.LikeService;
import java.util.List;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.security.oauth2.jwt.Jwt;

/** Follower/following lists and a user's likes honour the private-account guard. */
class PrivateAccountListsControllerTest {

  private final FollowService followService = mock(FollowService.class);
  private final LikeService likeService = mock(LikeService.class);
  private final AuthenticatedUserService authenticatedUserService =
      mock(AuthenticatedUserService.class);
  private final PrivateAccountGuard guard = mock(PrivateAccountGuard.class);

  private final FollowController followController =
      new FollowController(followService, authenticatedUserService, guard);
  private final LikeController likeController =
      new LikeController(likeService, authenticatedUserService, guard);

  @Test
  @DisplayName("Should check the optional viewer before listing followers")
  void followersChecksViewer() {
    Jwt jwt = mock(Jwt.class);
    ResponseDTO<List<FollowDTO>> expected = new ResponseDTO<>("ok", List.of());
    when(authenticatedUserService.getUserIdOrNull(jwt)).thenReturn(20L);
    when(followService.getFollowers(10L, 0, 10)).thenReturn(expected);

    assertSame(expected, followController.getFollowers(jwt, 10L, 0, 10).getBody());
    verify(guard).requireAccess(20L, 10L);
  }

  @Test
  @DisplayName("Should not list followers or following when the guard denies access")
  void followListsDenied() {
    when(authenticatedUserService.getUserIdOrNull(null)).thenReturn(null);
    doThrow(new ForbiddenException("privada")).when(guard).requireAccess(null, 10L);

    assertThrows(ForbiddenException.class, () -> followController.getFollowers(null, 10L, 0, 10));
    assertThrows(ForbiddenException.class, () -> followController.getFollowing(null, 10L, 0, 10));
    verifyNoInteractions(followService);
  }

  @Test
  @DisplayName("Should not list a user's likes when the guard denies access")
  void likesDenied() {
    when(authenticatedUserService.getUserIdOrNull(null)).thenReturn(null);
    doThrow(new ForbiddenException("privada")).when(guard).requireAccess(null, 10L);

    assertThrows(ForbiddenException.class, () -> likeController.getLikes(null, 10L));
    assertThrows(ForbiddenException.class, () -> likeController.getLikes(null, 10L, 0, 10));
    verifyNoInteractions(likeService);
  }

  @Test
  @DisplayName("Should list likes once the guard allows the viewer")
  void likesAllowed() {
    Jwt jwt = mock(Jwt.class);
    ResponseDTO<List<LikeDTO>> expected = new ResponseDTO<>("ok", List.of());
    when(authenticatedUserService.getUserIdOrNull(jwt)).thenReturn(20L);
    when(likeService.getLikes(10L)).thenReturn(expected);

    assertSame(expected, likeController.getLikes(jwt, 10L).getBody());
    verify(guard).requireAccess(20L, 10L);
  }
}
