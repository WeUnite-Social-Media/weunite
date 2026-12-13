package com.weunite.api.auth.service;

import com.weunite.api.common.exception.TooManyRequestsException;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.Locale;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;
import org.springframework.stereotype.Component;

/**
 * Brute-force protection for the unauthenticated auth endpoints: fixed 15-minute windows of
 * attempts per account (username / e-mail) and per client address.
 *
 * <p>Account keys do not include the IP on purpose: the IP is easy to rotate (and behind a proxy it
 * is the proxy's), so an account key that depended on it could be bypassed. The IP limits are
 * generous for the same reason: they only stop one address from sweeping many accounts.
 *
 * <p>Counters live in this JVM's memory. A deployment with several API instances multiplies the
 * effective limits by the number of instances; a shared store (e.g. Redis) would be needed for an
 * exact limit.
 */
@Component
public class AuthRateLimiter {

  static final Duration WINDOW = Duration.ofMinutes(15);

  static final int LOGIN_FAILURES_PER_USERNAME = 10;
  static final int LOGIN_FAILURES_PER_IP = 100;
  static final int CODE_ATTEMPTS_PER_EMAIL = 5;
  static final int CODE_ATTEMPTS_PER_IP = 60;
  static final int RESET_REQUESTS_PER_EMAIL = 3;
  static final int RESET_REQUESTS_PER_IP = 30;
  static final int RESET_PASSWORD_PER_IP = 30;
  static final int RESET_PASSWORD_GLOBAL = 300;

  private static final int PRUNE_THRESHOLD = 10_000;

  private record Window(Instant start, int count) {}

  private final Clock clock;
  private final Map<String, Window> windows = new ConcurrentHashMap<>();

  public AuthRateLimiter() {
    this(Clock.systemUTC());
  }

  public AuthRateLimiter(Clock clock) {
    this.clock = clock;
  }

  // ---- login: only failures count; a success clears the username ----

  public void requireLoginAllowed(String username, String ip) {
    requireBelow("login-user:" + normalize(username), LOGIN_FAILURES_PER_USERNAME);
    requireBelow("login-ip:" + ip, LOGIN_FAILURES_PER_IP);
  }

  public void recordLoginFailure(String username, String ip) {
    increment("login-user:" + normalize(username));
    increment("login-ip:" + ip);
  }

  public void recordLoginSuccess(String username) {
    windows.remove("login-user:" + normalize(username));
  }

  // ---- code checks, reset requests, reset-password: every attempt counts ----

  public void requireCodeAttemptAllowed(String email, String ip) {
    consume("code-email:" + normalize(email), CODE_ATTEMPTS_PER_EMAIL);
    consume("code-ip:" + ip, CODE_ATTEMPTS_PER_IP);
  }

  public void requireResetRequestAllowed(String email, String ip) {
    consume("reset-request-email:" + normalize(email), RESET_REQUESTS_PER_EMAIL);
    consume("reset-request-ip:" + ip, RESET_REQUESTS_PER_IP);
  }

  /** The reset code is the only key of this request, so only the address and a global cap apply. */
  public void requireResetPasswordAllowed(String ip) {
    consume("reset-password-ip:" + ip, RESET_PASSWORD_PER_IP);
    consume("reset-password-global", RESET_PASSWORD_GLOBAL);
  }

  // ---- internals ----

  private void requireBelow(String key, int limit) {
    Window window = currentWindow(key);
    if (window != null && window.count() >= limit) {
      throw tooManyRequests(window);
    }
  }

  private void consume(String key, int limit) {
    Instant now = clock.instant();
    Window updated =
        windows.compute(
            key,
            (k, current) -> {
              if (current == null || !current.start().plus(WINDOW).isAfter(now)) {
                return new Window(now, 1);
              }
              return new Window(current.start(), current.count() + 1);
            });
    prune(now);
    if (updated.count() > limit) {
      throw tooManyRequests(updated);
    }
  }

  private void increment(String key) {
    Instant now = clock.instant();
    windows.compute(
        key,
        (k, current) -> {
          if (current == null || !current.start().plus(WINDOW).isAfter(now)) {
            return new Window(now, 1);
          }
          return new Window(current.start(), current.count() + 1);
        });
    prune(now);
  }

  private Window currentWindow(String key) {
    Window window = windows.get(key);
    if (window == null || !window.start().plus(WINDOW).isAfter(clock.instant())) {
      return null;
    }
    return window;
  }

  private TooManyRequestsException tooManyRequests(Window window) {
    long retryAfter =
        Math.max(1, Duration.between(clock.instant(), window.start().plus(WINDOW)).getSeconds());
    return new TooManyRequestsException(
        "Muitas tentativas. Tente novamente em alguns minutos.", retryAfter);
  }

  /** Drops expired windows once the map grows, so an attacker cannot exhaust memory. */
  private void prune(Instant now) {
    if (windows.size() < PRUNE_THRESHOLD) {
      return;
    }
    windows.entrySet().removeIf(entry -> !entry.getValue().start().plus(WINDOW).isAfter(now));
  }

  private static String normalize(String value) {
    return value == null ? "" : value.trim().toLowerCase(Locale.ROOT);
  }
}
