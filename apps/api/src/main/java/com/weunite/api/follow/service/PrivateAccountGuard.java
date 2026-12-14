package com.weunite.api.follow.service;

import com.weunite.api.common.exception.ForbiddenException;
import com.weunite.api.follow.domain.Follow;
import com.weunite.api.follow.repository.FollowRepository;
import com.weunite.api.users.domain.User;
import com.weunite.api.users.exception.UserNotFoundException;
import com.weunite.api.users.repository.UserRepository;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Who may read the follower/following lists and the likes of a private account: its owner and its
 * accepted followers. Everyone else, anonymous visitors included, gets a 403.
 */
@Service
public class PrivateAccountGuard {

  private final UserRepository userRepository;
  private final FollowRepository followRepository;

  public PrivateAccountGuard(UserRepository userRepository, FollowRepository followRepository) {
    this.userRepository = userRepository;
    this.followRepository = followRepository;
  }

  /**
   * @param viewerId the authenticated user, or null for an anonymous request
   * @param ownerId the account whose data is being read
   */
  @Transactional(readOnly = true)
  public void requireAccess(Long viewerId, Long ownerId) {
    User owner = userRepository.findById(ownerId).orElseThrow(UserNotFoundException::new);
    if (!owner.isPrivate() || ownerId.equals(viewerId)) {
      return;
    }

    boolean acceptedFollower =
        viewerId != null
            && followRepository
                .findByFollowerIdAndFollowedId(viewerId, ownerId)
                .filter(follow -> follow.getStatus() == Follow.FollowStatus.ACCEPTED)
                .isPresent();
    if (!acceptedFollower) {
      throw new ForbiddenException("Esta conta e privada.");
    }
  }
}
