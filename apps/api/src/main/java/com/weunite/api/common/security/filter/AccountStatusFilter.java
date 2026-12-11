package com.weunite.api.common.security.filter;

import com.weunite.api.users.repository.UserRepository;
import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import java.io.IOException;
import java.time.Instant;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationToken;
import org.springframework.web.filter.OncePerRequestFilter;

/**
 * Rejects requests made with a still-valid JWT whose account has been banned or suspended after
 * the token was issued. Tokens live for days, so the account state is checked on every
 * authenticated request instead of only at login.
 *
 * <p>Tokens without an {@code id} claim are left alone: they cannot be tied to an account.
 */
public class AccountStatusFilter extends OncePerRequestFilter {

  static final String BLOCKED_BODY =
      "{\"message\":\"Sua conta está banida ou suspensa\",\"error\":\"UNAUTHORIZED_EXCEPTION\"}";

  private final UserRepository userRepository;

  public AccountStatusFilter(UserRepository userRepository) {
    this.userRepository = userRepository;
  }

  @Override
  protected void doFilterInternal(
      HttpServletRequest request, HttpServletResponse response, FilterChain filterChain)
      throws ServletException, IOException {
    Authentication authentication = SecurityContextHolder.getContext().getAuthentication();

    if (authentication instanceof JwtAuthenticationToken jwtAuthentication) {
      Long userId = extractUserId(jwtAuthentication.getToken());

      if (userId != null && userRepository.isBlocked(userId, Instant.now())) {
        SecurityContextHolder.clearContext();
        response.setStatus(HttpStatus.UNAUTHORIZED.value());
        response.setContentType(MediaType.APPLICATION_JSON_VALUE);
        response.setCharacterEncoding("UTF-8");
        response.getWriter().write(BLOCKED_BODY);
        return;
      }
    }

    filterChain.doFilter(request, response);
  }

  private Long extractUserId(Jwt jwt) {
    Object claim = jwt.getClaim("id");

    if (claim instanceof Number number) {
      return number.longValue();
    }

    if (claim instanceof String value && !value.isBlank()) {
      try {
        return Long.parseLong(value.trim());
      } catch (NumberFormatException exception) {
        return null;
      }
    }

    return null;
  }
}
