package com.weunite.api.common.security;

import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.weunite.api.common.security.service.AccountStatusValidator;
import com.weunite.api.users.repository.UserRepository;
import java.lang.reflect.Constructor;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.Optional;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.security.oauth2.jwt.Jwt;

class AccountStatusValidatorCacheTest {

  private static final class MutableClock extends Clock {
    private Instant now = Instant.parse("2026-12-13T12:00:00Z");

    void advance(Duration duration) {
      now = now.plus(duration);
    }

    @Override
    public java.time.ZoneId getZone() {
      return ZoneOffset.UTC;
    }

    @Override
    public Clock withZone(java.time.ZoneId zone) {
      return this;
    }

    @Override
    public Instant instant() {
      return now;
    }
  }

  private static Jwt jwtOf(long userId) {
    return Jwt.withTokenValue("t")
        .header("alg", "RS256")
        .claim("id", String.valueOf(userId))
        .build();
  }

  private static UserRepository.AccountStatusProjection status(boolean banned) {
    UserRepository.AccountStatusProjection status =
        mock(UserRepository.AccountStatusProjection.class);
    when(status.getIsBanned()).thenReturn(banned);
    when(status.getIsSuspended()).thenReturn(false);
    return status;
  }

  private AccountStatusValidator validator(UserRepository repository, Clock clock)
      throws Exception {
    Constructor<AccountStatusValidator> constructor =
        AccountStatusValidator.class.getDeclaredConstructor(UserRepository.class, Clock.class);
    constructor.setAccessible(true);
    return constructor.newInstance(repository, clock);
  }

  @Test
  @DisplayName("The status is cached for a few seconds, then checked again")
  void cachesThenRechecks() throws Exception {
    UserRepository repository = mock(UserRepository.class);
    MutableClock clock = new MutableClock();
    UserRepository.AccountStatusProjection active = status(false);
    UserRepository.AccountStatusProjection banned = status(true);
    when(repository.findAccountStatusById(1L)).thenReturn(Optional.of(active), Optional.of(banned));
    AccountStatusValidator validator = validator(repository, clock);

    assertFalse(validator.validate(jwtOf(1)).hasErrors());
    // Banned in the meantime, but still inside the cache window: one query so far.
    assertFalse(validator.validate(jwtOf(1)).hasErrors());
    verify(repository, times(1)).findAccountStatusById(1L);

    clock.advance(Duration.ofSeconds(11));

    assertTrue(validator.validate(jwtOf(1)).hasErrors());
    verify(repository, times(2)).findAccountStatusById(1L);
  }

  @Test
  @DisplayName("A token without a usable id claim is rejected")
  void rejectsTokenWithoutId() throws Exception {
    AccountStatusValidator validator = validator(mock(UserRepository.class), new MutableClock());

    Jwt withoutId = Jwt.withTokenValue("t").header("alg", "RS256").claim("sub", "x").build();

    assertTrue(validator.validate(withoutId).hasErrors());
  }
}
