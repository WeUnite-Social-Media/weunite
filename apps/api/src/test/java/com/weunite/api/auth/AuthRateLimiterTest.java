package com.weunite.api.auth;

import static org.junit.jupiter.api.Assertions.assertDoesNotThrow;
import static org.junit.jupiter.api.Assertions.assertThrows;

import com.weunite.api.auth.service.AuthRateLimiter;
import com.weunite.api.common.exception.TooManyRequestsException;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.ZoneOffset;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

class AuthRateLimiterTest {

  /** A clock the test can move forward. */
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

  private final MutableClock clock = new MutableClock();
  private final AuthRateLimiter limiter = new AuthRateLimiter(clock);

  @Test
  @DisplayName("Login is blocked for a username after too many failures, from any IP")
  void loginBlockedPerUsername() {
    for (int i = 0; i < 10; i++) {
      limiter.requireLoginAllowed("alice", "10.0.0." + i);
      limiter.recordLoginFailure("alice", "10.0.0." + i);
    }

    assertThrows(
        TooManyRequestsException.class, () -> limiter.requireLoginAllowed("alice", "10.9.9.9"));
    // Other usernames are not affected.
    assertDoesNotThrow(() -> limiter.requireLoginAllowed("bob", "10.9.9.9"));
  }

  @Test
  @DisplayName("Username matching ignores case and surrounding spaces")
  void usernameIsNormalized() {
    for (int i = 0; i < 10; i++) {
      limiter.recordLoginFailure(i % 2 == 0 ? "Alice" : " alice ", "10.0.0.1");
    }

    assertThrows(
        TooManyRequestsException.class, () -> limiter.requireLoginAllowed("ALICE", "10.0.0.2"));
  }

  @Test
  @DisplayName("A successful login clears the failures of that username")
  void successResetsUsername() {
    for (int i = 0; i < 9; i++) {
      limiter.recordLoginFailure("alice", "10.0.0.1");
    }
    limiter.recordLoginSuccess("alice");
    for (int i = 0; i < 9; i++) {
      limiter.recordLoginFailure("alice", "10.0.0.1");
    }

    assertDoesNotThrow(() -> limiter.requireLoginAllowed("alice", "10.0.0.1"));
  }

  @Test
  @DisplayName("Login is blocked per IP when one address tries many usernames")
  void loginBlockedPerIp() {
    for (int i = 0; i < 100; i++) {
      limiter.recordLoginFailure("user" + i, "10.0.0.1");
    }

    assertThrows(
        TooManyRequestsException.class, () -> limiter.requireLoginAllowed("fresh", "10.0.0.1"));
    assertDoesNotThrow(() -> limiter.requireLoginAllowed("fresh", "10.0.0.2"));
  }

  @Test
  @DisplayName("The block lasts until the window ends, then attempts are allowed again")
  void windowExpires() {
    for (int i = 0; i < 10; i++) {
      limiter.recordLoginFailure("alice", "10.0.0.1");
    }
    assertThrows(
        TooManyRequestsException.class, () -> limiter.requireLoginAllowed("alice", "10.0.0.1"));

    clock.advance(Duration.ofMinutes(16));

    assertDoesNotThrow(() -> limiter.requireLoginAllowed("alice", "10.0.0.1"));
  }

  @Test
  @DisplayName("Code checks (verify-email / verify-reset-token) allow 5 attempts per e-mail")
  void codeAttemptsPerEmail() {
    for (int i = 0; i < 5; i++) {
      limiter.requireCodeAttemptAllowed("Alice@Example.com", "10.0.0." + i);
    }

    assertThrows(
        TooManyRequestsException.class,
        () -> limiter.requireCodeAttemptAllowed("alice@example.com", "10.1.1.1"));
    assertDoesNotThrow(() -> limiter.requireCodeAttemptAllowed("bob@example.com", "10.1.1.1"));
  }

  @Test
  @DisplayName("Asking for a reset code is limited to 3 per e-mail")
  void resetRequestsPerEmail() {
    for (int i = 0; i < 3; i++) {
      limiter.requireResetRequestAllowed("alice@example.com", "10.0.0.1");
    }

    assertThrows(
        TooManyRequestsException.class,
        () -> limiter.requireResetRequestAllowed("alice@example.com", "10.0.0.1"));
  }

  @Test
  @DisplayName("reset-password guesses (token only) are limited per IP and globally")
  void resetPasswordGuesses() {
    for (int i = 0; i < 30; i++) {
      limiter.requireResetPasswordAllowed("10.0.0.1");
    }
    assertThrows(
        TooManyRequestsException.class, () -> limiter.requireResetPasswordAllowed("10.0.0.1"));

    // Many different IPs together still hit the global cap (300 per window).
    AuthRateLimiter distributed = new AuthRateLimiter(clock);
    for (int i = 0; i < 300; i++) {
      distributed.requireResetPasswordAllowed("10." + (i / 250) + "." + (i % 250) + ".1");
    }
    assertThrows(
        TooManyRequestsException.class,
        () -> distributed.requireResetPasswordAllowed("10.200.0.1"));
  }
}
