package com.weunite.api.common.security.filter;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

import java.util.concurrent.atomic.AtomicLong;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.mock.web.MockFilterChain;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.mock.web.MockHttpServletResponse;

class RateLimitFilterTest {

  private final AtomicLong now = new AtomicLong(1_000_000L);

  private MockHttpServletResponse call(
      RateLimitFilter filter, String method, String uri, String remoteAddr) throws Exception {
    return call(filter, method, uri, remoteAddr, null);
  }

  private MockHttpServletResponse call(
      RateLimitFilter filter, String method, String uri, String remoteAddr, String forwardedFor)
      throws Exception {
    MockHttpServletRequest request = new MockHttpServletRequest(method, uri);
    request.setRemoteAddr(remoteAddr);
    if (forwardedFor != null) {
      request.addHeader("X-Forwarded-For", forwardedFor);
    }
    MockHttpServletResponse response = new MockHttpServletResponse();
    filter.doFilter(request, response, new MockFilterChain());
    return response;
  }

  @Test
  @DisplayName("Should answer 429 with Retry-After once a client exceeds the login limit")
  void loginIsLimitedPerClient() throws Exception {
    RateLimitFilter filter = new RateLimitFilter(false, now::get);

    for (int i = 0; i < 20; i++) {
      assertEquals(200, call(filter, "POST", "/api/auth/login", "10.0.0.1").getStatus());
    }

    MockHttpServletResponse blocked = call(filter, "POST", "/api/auth/login", "10.0.0.1");
    assertEquals(429, blocked.getStatus());
    assertNotNull(blocked.getHeader("Retry-After"));
    assertTrue(blocked.getContentAsString().contains("TOO_MANY_REQUESTS"));

    assertEquals(200, call(filter, "POST", "/api/auth/login", "10.0.0.2").getStatus());
  }

  @Test
  @DisplayName("Should limit the body-based code endpoints per client address")
  void bodyBasedCodeEndpointsAreLimitedPerClient() throws Exception {
    RateLimitFilter filter = new RateLimitFilter(false, now::get);

    for (String uri :
        new String[] {
          "/api/auth/verify-email", "/api/auth/verify-reset-token", "/api/auth/reset-password"
        }) {
      for (int i = 0; i < 10; i++) {
        assertEquals(200, call(filter, "POST", uri, "10.0.0.7").getStatus());
      }
      assertEquals(429, call(filter, "POST", uri, "10.0.0.7").getStatus());
      assertEquals(200, call(filter, "POST", uri, "10.0.0.8").getStatus());
    }
  }

  @Test
  @DisplayName("Should allow requests again after the window has passed")
  void windowResets() throws Exception {
    RateLimitFilter filter = new RateLimitFilter(false, now::get);

    for (int i = 0; i < 5; i++) {
      call(filter, "POST", "/api/auth/send-reset-password", "10.0.0.1");
    }
    assertEquals(
        429, call(filter, "POST", "/api/auth/send-reset-password", "10.0.0.1").getStatus());

    now.addAndGet(60_000L);

    assertEquals(
        200, call(filter, "POST", "/api/auth/send-reset-password", "10.0.0.1").getStatus());
  }

  @Test
  @DisplayName("Should not limit endpoints other than the auth ones")
  void otherEndpointsAreNotLimited() throws Exception {
    RateLimitFilter filter = new RateLimitFilter(false, now::get);

    for (int i = 0; i < 500; i++) {
      assertEquals(200, call(filter, "GET", "/api/posts/get", "10.0.0.1").getStatus());
    }
    for (int i = 0; i < 50; i++) {
      assertEquals(200, call(filter, "GET", "/api/auth/login", "10.0.0.1").getStatus());
    }
  }

  @Test
  @DisplayName("Should cap guesses against one e-mail across different clients")
  void verificationGuessesAreLimitedPerAccount() throws Exception {
    RateLimitFilter filter = new RateLimitFilter(false, now::get);

    for (int i = 0; i < 10; i++) {
      MockHttpServletResponse response =
          call(filter, "POST", "/api/auth/verify-email/victim@x.com", "10.0.0." + i);
      assertEquals(200, response.getStatus());
    }

    assertEquals(
        429, call(filter, "POST", "/api/auth/verify-email/victim@x.com", "10.0.1.1").getStatus());
    assertEquals(
        429, call(filter, "POST", "/api/auth/verify-email/VICTIM%40X.COM", "10.0.1.2").getStatus());
    assertEquals(
        200, call(filter, "POST", "/api/auth/verify-email/other@x.com", "10.0.1.3").getStatus());
  }

  @Test
  @DisplayName("Should cap total password reset attempts regardless of the client")
  void resetPasswordHasGlobalCap() throws Exception {
    RateLimitFilter filter = new RateLimitFilter(false, now::get);

    int allowed = 0;
    for (int client = 0; client < 20; client++) {
      for (int attempt = 0; attempt < 10; attempt++) {
        String uri = "/api/auth/reset-password/" + (100000 + client * 10 + attempt);
        int status = call(filter, "POST", uri, "10.1.0." + client).getStatus();
        if (status == 200) {
          allowed++;
        }
      }
    }

    assertEquals(120, allowed);
  }

  @Test
  @DisplayName("Should use the last X-Forwarded-For hop only when configured to trust it")
  void forwardedForIsOnlyTrustedWhenEnabled() throws Exception {
    RateLimitFilter trusting = new RateLimitFilter(true, now::get);
    RateLimitFilter ignoring = new RateLimitFilter(false, now::get);

    for (int i = 0; i < 5; i++) {
      String spoofedChain = "6.6.6." + i + ", 9.9.9.9";
      call(trusting, "POST", "/api/auth/send-reset-password", "172.16.0.1", spoofedChain);
      call(ignoring, "POST", "/api/auth/send-reset-password", "172.16.0.1", "6.6.6." + i);
    }

    // trusting: all five requests came from 9.9.9.9 (the hop the proxy added) -> sixth is blocked
    assertEquals(
        429,
        call(trusting, "POST", "/api/auth/send-reset-password", "172.16.0.1", "1.1.1.1, 9.9.9.9")
            .getStatus());
    // ignoring: the header is spoofable, the bucket is the connection address
    assertEquals(
        429,
        call(ignoring, "POST", "/api/auth/send-reset-password", "172.16.0.1", "7.7.7.7")
            .getStatus());
    // a different connection address still has its own bucket
    assertEquals(
        200,
        call(ignoring, "POST", "/api/auth/send-reset-password", "172.16.0.2", "7.7.7.7")
            .getStatus());
  }
}
