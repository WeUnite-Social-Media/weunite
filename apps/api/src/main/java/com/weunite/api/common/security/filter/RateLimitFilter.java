package com.weunite.api.common.security.filter;

import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import java.io.IOException;
import java.net.URLDecoder;
import java.nio.charset.StandardCharsets;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;
import java.util.function.LongSupplier;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.util.AntPathMatcher;
import org.springframework.web.filter.OncePerRequestFilter;

/**
 * Fixed-window rate limiter for the unauthenticated auth endpoints, which are the ones that can be
 * brute-forced (login, 6-digit e-mail and password-reset codes) or abused to send e-mail.
 *
 * <p>Counters live in memory, so limits are per application instance and reset on restart. That is
 * enough for a single-instance deployment; use a shared store if the API is scaled out.
 *
 * <p>The client address is {@code request.getRemoteAddr()}. Only set {@code
 * app.rate-limit.trust-forwarded-for=true} when the API sits behind exactly one reverse proxy that
 * appends the real client address to {@code X-Forwarded-For}; otherwise the header is spoofable
 * and, without it, every user behind the proxy would share one bucket.
 */
public class RateLimitFilter extends OncePerRequestFilter {

  /** What a rule counts requests by. */
  enum Scope {
    /** One bucket per client address. */
    CLIENT,
    /** One bucket per request path, i.e. per targeted account, whatever the client. */
    TARGET,
    /** One bucket for the whole application. */
    GLOBAL
  }

  record Rule(
      String name,
      String method,
      String pattern,
      Scope scope,
      int maxRequests,
      long windowMillis) {}

  private static final long MINUTE = 60_000L;
  private static final long TEN_MINUTES = 10 * MINUTE;
  private static final int MAX_TRACKED_KEYS = 50_000;

  static final String TOO_MANY_REQUESTS_BODY =
      "{\"message\":\"Muitas tentativas. Tente novamente em instantes.\","
          + "\"error\":\"TOO_MANY_REQUESTS\"}";

  private static final List<Rule> RULES =
      List.of(
          new Rule("login", "POST", "/api/auth/login", Scope.CLIENT, 20, MINUTE),
          new Rule("signup", "POST", "/api/auth/signup", Scope.CLIENT, 10, MINUTE),
          new Rule("signup-company", "POST", "/api/auth/signup/company", Scope.CLIENT, 10, MINUTE),
          new Rule(
              "send-reset-password",
              "POST",
              "/api/auth/send-reset-password",
              Scope.CLIENT,
              5,
              MINUTE),
          new Rule("verify-email", "POST", "/api/auth/verify-email/*", Scope.CLIENT, 10, MINUTE),
          new Rule(
              "verify-email-account",
              "POST",
              "/api/auth/verify-email/*",
              Scope.TARGET,
              10,
              TEN_MINUTES),
          new Rule(
              "verify-reset-token",
              "POST",
              "/api/auth/verify-reset-token/*",
              Scope.CLIENT,
              10,
              MINUTE),
          new Rule(
              "verify-reset-token-account",
              "POST",
              "/api/auth/verify-reset-token/*",
              Scope.TARGET,
              10,
              TEN_MINUTES),
          new Rule(
              "reset-password", "POST", "/api/auth/reset-password/*", Scope.CLIENT, 10, MINUTE),
          // Body-based variants (e-mail and code in the JSON body): the per-account limits live in
          // AuthRateLimiter, so this only caps what a single client address can try.
          new Rule("verify-email-body", "POST", "/api/auth/verify-email", Scope.CLIENT, 10, MINUTE),
          new Rule(
              "verify-reset-token-body",
              "POST",
              "/api/auth/verify-reset-token",
              Scope.CLIENT,
              10,
              MINUTE),
          new Rule(
              "reset-password-body", "POST", "/api/auth/reset-password", Scope.CLIENT, 10, MINUTE),
          // The reset code alone identifies the account, so also cap the total guesses per minute.
          new Rule(
              "reset-password-global",
              "POST",
              "/api/auth/reset-password/*",
              Scope.GLOBAL,
              120,
              MINUTE));

  private static final class Counter {
    private final long windowMillis;
    private long windowStart;
    private int count;

    private Counter(long windowMillis, long now) {
      this.windowMillis = windowMillis;
      this.windowStart = now;
    }
  }

  private final Map<String, Counter> counters = new ConcurrentHashMap<>();
  private final AntPathMatcher pathMatcher = new AntPathMatcher();
  private final boolean trustForwardedFor;
  private final LongSupplier clock;

  public RateLimitFilter(boolean trustForwardedFor) {
    this(trustForwardedFor, System::currentTimeMillis);
  }

  RateLimitFilter(boolean trustForwardedFor, LongSupplier clock) {
    this.trustForwardedFor = trustForwardedFor;
    this.clock = clock;
  }

  @Override
  protected void doFilterInternal(
      HttpServletRequest request, HttpServletResponse response, FilterChain filterChain)
      throws ServletException, IOException {
    String method = request.getMethod();
    String path = request.getRequestURI();

    for (Rule rule : RULES) {
      if (!rule.method().equalsIgnoreCase(method) || !pathMatcher.match(rule.pattern(), path)) {
        continue;
      }

      long retryAfterSeconds = tryAcquire(rule, keyFor(rule, request, path));
      if (retryAfterSeconds > 0) {
        reject(response, retryAfterSeconds);
        return;
      }
    }

    filterChain.doFilter(request, response);
  }

  /** Returns 0 when the request is allowed, otherwise the seconds until the window resets. */
  private long tryAcquire(Rule rule, String key) {
    long now = clock.getAsLong();

    if (counters.size() > MAX_TRACKED_KEYS) {
      counters.entrySet().removeIf(entry -> isExpired(entry.getValue(), now));
    }

    Counter counter =
        counters.computeIfAbsent(key, ignored -> new Counter(rule.windowMillis(), now));

    synchronized (counter) {
      if (isExpired(counter, now)) {
        counter.windowStart = now;
        counter.count = 0;
      }

      counter.count++;

      if (counter.count <= rule.maxRequests()) {
        return 0;
      }

      long remainingMillis = counter.windowStart + counter.windowMillis - now;
      return Math.max(1, (remainingMillis + 999) / 1000);
    }
  }

  private boolean isExpired(Counter counter, long now) {
    return now - counter.windowStart >= counter.windowMillis;
  }

  private String keyFor(Rule rule, HttpServletRequest request, String path) {
    return switch (rule.scope()) {
      case CLIENT -> rule.name() + "|client|" + clientAddress(request);
      case TARGET -> rule.name() + "|target|" + normalize(path);
      case GLOBAL -> rule.name() + "|global";
    };
  }

  private String clientAddress(HttpServletRequest request) {
    if (trustForwardedFor) {
      String forwardedFor = request.getHeader("X-Forwarded-For");
      if (forwardedFor != null && !forwardedFor.isBlank()) {
        // The proxy appends the address it saw; earlier entries come from the client itself.
        String[] hops = forwardedFor.split(",");
        String lastHop = hops[hops.length - 1].trim();
        if (!lastHop.isEmpty()) {
          return lastHop;
        }
      }
    }

    return request.getRemoteAddr();
  }

  private String normalize(String path) {
    try {
      return URLDecoder.decode(path, StandardCharsets.UTF_8).toLowerCase(Locale.ROOT);
    } catch (IllegalArgumentException exception) {
      return path.toLowerCase(Locale.ROOT);
    }
  }

  private void reject(HttpServletResponse response, long retryAfterSeconds) throws IOException {
    response.setStatus(HttpStatus.TOO_MANY_REQUESTS.value());
    response.setHeader("Retry-After", String.valueOf(retryAfterSeconds));
    response.setContentType(MediaType.APPLICATION_JSON_VALUE);
    response.setCharacterEncoding("UTF-8");
    response.getWriter().write(TOO_MANY_REQUESTS_BODY);
  }
}
