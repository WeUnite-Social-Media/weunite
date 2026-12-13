package com.weunite.api.common.security.service;

import com.weunite.api.users.repository.UserRepository;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.security.oauth2.core.OAuth2Error;
import org.springframework.security.oauth2.core.OAuth2TokenValidator;
import org.springframework.security.oauth2.core.OAuth2TokenValidatorResult;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Component;

/**
 * Rejects a JWT whose user was banned, is suspended, or no longer exists.
 *
 * <p>Tokens last 15 days and there is no refresh endpoint, so without this a banned user keeps
 * every permission until the token expires. The result is cached per user for a few seconds so the
 * check costs at most one small query per user per interval, not one per request; a ban therefore
 * takes effect within {@link #CACHE_TTL}.
 */
@Component
public class AccountStatusValidator implements OAuth2TokenValidator<Jwt> {

  static final Duration CACHE_TTL = Duration.ofSeconds(10);
  private static final int MAX_CACHE_ENTRIES = 10_000;

  private static final OAuth2Error ACCOUNT_BLOCKED =
      new OAuth2Error("invalid_token", "A conta nao esta autorizada a acessar a plataforma.", null);

  private record Cached(boolean blocked, Instant checkedAt) {}

  private final UserRepository userRepository;
  private final Clock clock;
  private final Map<Long, Cached> cache = new ConcurrentHashMap<>();

  @Autowired
  public AccountStatusValidator(UserRepository userRepository) {
    this(userRepository, Clock.systemUTC());
  }

  AccountStatusValidator(UserRepository userRepository, Clock clock) {
    this.userRepository = userRepository;
    this.clock = clock;
  }

  @Override
  public OAuth2TokenValidatorResult validate(Jwt jwt) {
    Long userId = userId(jwt);
    if (userId == null || isBlocked(userId)) {
      return OAuth2TokenValidatorResult.failure(ACCOUNT_BLOCKED);
    }
    return OAuth2TokenValidatorResult.success();
  }

  private boolean isBlocked(Long userId) {
    Instant now = clock.instant();
    Cached cached = cache.get(userId);
    if (cached != null && cached.checkedAt().plus(CACHE_TTL).isAfter(now)) {
      return cached.blocked();
    }

    boolean blocked =
        userRepository
            .findAccountStatusById(userId)
            .map(
                status ->
                    Boolean.TRUE.equals(status.getIsBanned())
                        || (Boolean.TRUE.equals(status.getIsSuspended())
                            && (status.getSuspendedUntil() == null
                                || status.getSuspendedUntil().isAfter(now))))
            .orElse(true); // the user was deleted

    if (cache.size() >= MAX_CACHE_ENTRIES) {
      cache.clear();
    }
    cache.put(userId, new Cached(blocked, now));
    return blocked;
  }

  private static Long userId(Jwt jwt) {
    Object claim = jwt.getClaim("id");
    if (claim == null) {
      return null;
    }
    try {
      return Long.valueOf(claim.toString());
    } catch (NumberFormatException exception) {
      return null;
    }
  }
}
