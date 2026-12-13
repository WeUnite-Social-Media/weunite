package com.weunite.api.follow.service;

import static org.junit.jupiter.api.Assertions.assertDoesNotThrow;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

import com.weunite.api.common.exception.ForbiddenException;
import com.weunite.api.follow.domain.Follow;
import com.weunite.api.follow.repository.FollowRepository;
import com.weunite.api.users.domain.User;
import com.weunite.api.users.exception.UserNotFoundException;
import com.weunite.api.users.repository.UserRepository;
import java.util.Optional;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

@ExtendWith(MockitoExtension.class)
class PrivateAccountGuardTest {

  private static final Long OWNER = 10L;
  private static final Long VIEWER = 20L;

  @Mock private UserRepository userRepository;
  @Mock private FollowRepository followRepository;

  @InjectMocks private PrivateAccountGuard guard;

  private void owner(boolean isPrivate) {
    User user = mock(User.class);
    when(user.isPrivate()).thenReturn(isPrivate);
    when(userRepository.findById(OWNER)).thenReturn(Optional.of(user));
  }

  private void follow(Follow.FollowStatus status) {
    Follow follow = mock(Follow.class);
    when(follow.getStatus()).thenReturn(status);
    when(followRepository.findByFollowerIdAndFollowedId(VIEWER, OWNER))
        .thenReturn(Optional.of(follow));
  }

  @Test
  @DisplayName("Should allow anyone, even anonymous, on a public account")
  void publicAccount() {
    owner(false);

    assertDoesNotThrow(() -> guard.requireAccess(null, OWNER));
  }

  @Test
  @DisplayName("Should answer 403 to an anonymous visitor on a private account")
  void privateAnonymous() {
    owner(true);

    assertThrows(ForbiddenException.class, () -> guard.requireAccess(null, OWNER));
  }

  @Test
  @DisplayName("Should answer 403 to a visitor who does not follow the private account")
  void privateNotFollowing() {
    owner(true);
    when(followRepository.findByFollowerIdAndFollowedId(VIEWER, OWNER))
        .thenReturn(Optional.empty());

    assertThrows(ForbiddenException.class, () -> guard.requireAccess(VIEWER, OWNER));
  }

  @Test
  @DisplayName("Should answer 403 while the follow request is still pending or was rejected")
  void privatePendingOrRejected() {
    owner(true);
    follow(Follow.FollowStatus.PENDING);
    assertThrows(ForbiddenException.class, () -> guard.requireAccess(VIEWER, OWNER));

    follow(Follow.FollowStatus.REJECTED);
    assertThrows(ForbiddenException.class, () -> guard.requireAccess(VIEWER, OWNER));
  }

  @Test
  @DisplayName("Should allow an accepted follower of a private account")
  void privateAcceptedFollower() {
    owner(true);
    follow(Follow.FollowStatus.ACCEPTED);

    assertDoesNotThrow(() -> guard.requireAccess(VIEWER, OWNER));
  }

  @Test
  @DisplayName("Should allow the owner of a private account")
  void privateOwner() {
    owner(true);

    assertDoesNotThrow(() -> guard.requireAccess(OWNER, OWNER));
  }

  @Test
  @DisplayName("Should answer 404 for an unknown account")
  void unknownAccount() {
    when(userRepository.findById(OWNER)).thenReturn(Optional.empty());

    assertThrows(UserNotFoundException.class, () -> guard.requireAccess(VIEWER, OWNER));
  }
}
