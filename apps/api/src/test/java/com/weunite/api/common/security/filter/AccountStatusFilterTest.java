package com.weunite.api.common.security.filter;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

import com.weunite.api.users.repository.UserRepository;
import java.time.Instant;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.mock.web.MockFilterChain;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.mock.web.MockHttpServletResponse;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationToken;

@ExtendWith(MockitoExtension.class)
class AccountStatusFilterTest {

  @Mock private UserRepository userRepository;

  @AfterEach
  void clearSecurityContext() {
    SecurityContextHolder.clearContext();
  }

  private void authenticateWith(String claimName, Object claimValue) {
    Jwt jwt =
        Jwt.withTokenValue("token")
            .header("alg", "RS256")
            .subject("someone")
            .claim(claimName, claimValue)
            .build();
    SecurityContextHolder.getContext().setAuthentication(new JwtAuthenticationToken(jwt));
  }

  @Test
  @DisplayName("Should answer 401 and stop the chain when the account is banned or suspended")
  void blockedAccountIsRejected() throws Exception {
    authenticateWith("id", "5");
    when(userRepository.isBlocked(any(Long.class), any(Instant.class))).thenReturn(true);

    MockHttpServletResponse response = new MockHttpServletResponse();
    MockFilterChain chain = new MockFilterChain();

    new AccountStatusFilter(userRepository)
        .doFilter(new MockHttpServletRequest("GET", "/api/posts/get"), response, chain);

    assertEquals(401, response.getStatus());
    assertTrue(response.getContentAsString().contains("UNAUTHORIZED_EXCEPTION"));
    assertNull(chain.getRequest(), "the request must not reach the controller");
  }

  @Test
  @DisplayName("Should let the request through when the account is in good standing")
  void activeAccountPasses() throws Exception {
    authenticateWith("id", 5L);
    when(userRepository.isBlocked(any(Long.class), any(Instant.class))).thenReturn(false);

    MockHttpServletResponse response = new MockHttpServletResponse();
    MockFilterChain chain = new MockFilterChain();

    new AccountStatusFilter(userRepository)
        .doFilter(new MockHttpServletRequest("GET", "/api/posts/get"), response, chain);

    assertEquals(200, response.getStatus());
    assertNotNull(chain.getRequest());
  }

  @Test
  @DisplayName("Should not touch the database for tokens without an id claim")
  void tokenWithoutIdClaimPasses() throws Exception {
    authenticateWith("role", "USER");

    MockFilterChain chain = new MockFilterChain();

    new AccountStatusFilter(userRepository)
        .doFilter(
            new MockHttpServletRequest("GET", "/api/reports/all"),
            new MockHttpServletResponse(),
            chain);

    assertNotNull(chain.getRequest());
    verifyNoInteractions(userRepository);
  }

  @Test
  @DisplayName("Should not touch the database for anonymous requests")
  void anonymousRequestPasses() throws Exception {
    MockFilterChain chain = new MockFilterChain();

    new AccountStatusFilter(userRepository)
        .doFilter(
            new MockHttpServletRequest("GET", "/api/posts/get"),
            new MockHttpServletResponse(),
            chain);

    assertNotNull(chain.getRequest());
    verifyNoInteractions(userRepository);
  }
}
