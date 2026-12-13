package com.weunite.api.auth;

import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.weunite.api.auth.controller.AuthController;
import com.weunite.api.auth.dto.LoginRequestDTO;
import com.weunite.api.auth.dto.VerifyEmailRequestDTO;
import com.weunite.api.auth.service.AuthRateLimiter;
import com.weunite.api.auth.service.AuthService;
import com.weunite.api.common.exception.TooManyRequestsException;
import com.weunite.api.common.exception.UnauthorizedException;
import com.weunite.api.common.response.ResponseDTO;
import jakarta.servlet.http.HttpServletRequest;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

class AuthControllerRateLimitTest {

  private final AuthService authService = mock(AuthService.class);
  private final AuthController controller =
      new AuthController(authService, new AuthRateLimiter(java.time.Clock.systemUTC()));

  private HttpServletRequest requestFrom(String ip) {
    HttpServletRequest request = mock(HttpServletRequest.class);
    when(request.getRemoteAddr()).thenReturn(ip);
    return request;
  }

  @Test
  @DisplayName("Login answers 429 (without hitting the service) after 10 wrong passwords")
  void loginIsThrottledAfterRepeatedFailures() {
    LoginRequestDTO wrong = new LoginRequestDTO("alice", "wrong");
    when(authService.login(any()))
        .thenThrow(new UnauthorizedException("Usuário ou senha inválidos"));

    for (int i = 0; i < 10; i++) {
      assertThrows(
          UnauthorizedException.class, () -> controller.login(wrong, requestFrom("10.0.0.1")));
    }

    assertThrows(
        TooManyRequestsException.class, () -> controller.login(wrong, requestFrom("10.0.0.2")));
    verify(authService, times(10)).login(any());
  }

  @Test
  @DisplayName("A successful login is not counted as a failure")
  void successfulLoginIsNotThrottled() {
    LoginRequestDTO ok = new LoginRequestDTO("alice", "right");
    when(authService.login(any())).thenReturn(new ResponseDTO<>("ok", null));

    for (int i = 0; i < 50; i++) {
      controller.login(ok, requestFrom("10.0.0.1"));
    }

    verify(authService, times(50)).login(any());
  }

  @Test
  @DisplayName("verify-email answers 429 after 5 code attempts for the same e-mail")
  void verifyEmailIsThrottled() {
    VerifyEmailRequestDTO guess = new VerifyEmailRequestDTO("000000");
    when(authService.verifyEmail(any(), any())).thenReturn(new ResponseDTO<>("ok", null));

    for (int i = 0; i < 5; i++) {
      controller.verifyEmail(guess, "alice@example.com", requestFrom("10.0.0." + i));
    }

    assertThrows(
        TooManyRequestsException.class,
        () -> controller.verifyEmail(guess, "alice@example.com", requestFrom("10.9.9.9")));
    verify(authService, times(5)).verifyEmail(any(), any());
    verify(authService, never()).resetPassword(any(), any());
  }
}
