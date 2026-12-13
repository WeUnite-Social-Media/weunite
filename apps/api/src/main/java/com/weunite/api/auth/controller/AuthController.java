package com.weunite.api.auth.controller;

import com.weunite.api.auth.dto.*;
import com.weunite.api.auth.dto.AuthDTO;
import com.weunite.api.auth.dto.ResetPasswordWithCodeRequestDTO;
import com.weunite.api.auth.dto.VerifyCodeRequestDTO;
import com.weunite.api.auth.service.AuthRateLimiter;
import com.weunite.api.auth.service.AuthService;
import com.weunite.api.common.exception.BaseException;
import com.weunite.api.common.response.ResponseDTO;
import com.weunite.api.users.dto.CreateUserRequestDTO;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.validation.annotation.Validated;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/auth")
@Validated
public class AuthController {

  private final AuthService authService;
  private final AuthRateLimiter rateLimiter;

  public AuthController(AuthService authService, AuthRateLimiter rateLimiter) {
    this.authService = authService;
    this.rateLimiter = rateLimiter;
  }

  @PostMapping("/signup")
  public ResponseEntity<ResponseDTO<AuthDTO>> signup(
      @RequestBody @Valid CreateUserRequestDTO createUserRequestDTO) {
    ResponseDTO<AuthDTO> signUpResponseDTO = authService.signUp(createUserRequestDTO);
    return ResponseEntity.status(HttpStatus.CREATED).body(signUpResponseDTO);
  }

  @PostMapping("/signup/company")
  public ResponseEntity<ResponseDTO<AuthDTO>> signupCompany(
      @RequestBody @Valid CreateUserRequestDTO createUserRequestDTO) {
    ResponseDTO<AuthDTO> signUpResponseDTO = authService.signUp(createUserRequestDTO);
    return ResponseEntity.status(HttpStatus.CREATED).body(signUpResponseDTO);
  }

  @PostMapping("/login")
  public ResponseEntity<ResponseDTO<AuthDTO>> login(
      @RequestBody @Valid LoginRequestDTO loginRequestDTO, HttpServletRequest request) {
    String ip = request.getRemoteAddr();
    rateLimiter.requireLoginAllowed(loginRequestDTO.username(), ip);

    ResponseDTO<AuthDTO> loginRequest;
    try {
      loginRequest = authService.login(loginRequestDTO);
    } catch (BaseException exception) {
      // Wrong password, unverified e-mail, banned or suspended: all count as a failed attempt.
      rateLimiter.recordLoginFailure(loginRequestDTO.username(), ip);
      throw exception;
    }

    rateLimiter.recordLoginSuccess(loginRequestDTO.username());
    return ResponseEntity.status(HttpStatus.OK).body(loginRequest);
  }

  /** Verifies the e-mail with the code sent to it; the code only counts for that e-mail's user. */
  @PostMapping("/verify-email")
  public ResponseEntity<ResponseDTO<AuthDTO>> verifyEmailByBody(
      @RequestBody @Valid VerifyCodeRequestDTO verifyCodeRequestDTO, HttpServletRequest request) {
    rateLimiter.requireCodeAttemptAllowed(verifyCodeRequestDTO.email(), request.getRemoteAddr());
    ResponseDTO<AuthDTO> verifyEmailResponseDTO =
        authService.verifyEmail(
            new VerifyEmailRequestDTO(verifyCodeRequestDTO.code()), verifyCodeRequestDTO.email());
    return ResponseEntity.status(HttpStatus.OK).body(verifyEmailResponseDTO);
  }

  /**
   * @deprecated carries the e-mail in the path. Use {@code POST /verify-email}. Remove once web and
   *     mobile migrate (see auth/AGENTS.md).
   */
  @Deprecated
  @PostMapping("/verify-email/{email}")
  public ResponseEntity<ResponseDTO<AuthDTO>> verifyEmail(
      @RequestBody VerifyEmailRequestDTO verifyEmailRequestDTO,
      @PathVariable String email,
      HttpServletRequest request) {
    rateLimiter.requireCodeAttemptAllowed(email, request.getRemoteAddr());
    ResponseDTO<AuthDTO> verifyEmailResponseDTO =
        authService.verifyEmail(verifyEmailRequestDTO, email);
    return ResponseEntity.status(HttpStatus.OK).body(verifyEmailResponseDTO);
  }

  @PostMapping("/send-reset-password")
  public ResponseEntity<ResponseDTO<AuthDTO>> sendResetPassword(
      @RequestBody SendResetPasswordRequestDTO sendResetPasswordRequestDTO,
      HttpServletRequest request) {
    rateLimiter.requireResetRequestAllowed(
        sendResetPasswordRequestDTO.email(), request.getRemoteAddr());
    ResponseDTO<AuthDTO> sendResetPasswordResponseDTO =
        authService.sendResetPassword(sendResetPasswordRequestDTO);
    return ResponseEntity.status(HttpStatus.OK).body(sendResetPasswordResponseDTO);
  }

  /** Checks a password-reset code for the user of {@code email} (the code is not consumed). */
  @PostMapping("/verify-reset-token")
  public ResponseEntity<ResponseDTO<AuthDTO>> verifyResetTokenByBody(
      @RequestBody @Valid VerifyCodeRequestDTO verifyCodeRequestDTO, HttpServletRequest request) {
    rateLimiter.requireCodeAttemptAllowed(verifyCodeRequestDTO.email(), request.getRemoteAddr());
    ResponseDTO<AuthDTO> verifyResetTokenResponseDTO =
        authService.verifyResetPasswordToken(
            new VerifyResetTokenRequestDTO(verifyCodeRequestDTO.code()),
            verifyCodeRequestDTO.email());
    return ResponseEntity.status(HttpStatus.OK).body(verifyResetTokenResponseDTO);
  }

  /**
   * @deprecated carries the e-mail in the path. Use {@code POST /verify-reset-token}. Remove once
   *     web and mobile migrate (see auth/AGENTS.md).
   */
  @Deprecated
  @PostMapping("/verify-reset-token/{email}")
  public ResponseEntity<ResponseDTO<AuthDTO>> verifyResetToken(
      @RequestBody VerifyResetTokenRequestDTO verifyResetTokenRequestDTO,
      @PathVariable String email,
      HttpServletRequest request) {
    rateLimiter.requireCodeAttemptAllowed(email, request.getRemoteAddr());
    ResponseDTO<AuthDTO> verifyResetTokenResponseDTO =
        authService.verifyResetPasswordToken(verifyResetTokenRequestDTO, email);
    return ResponseEntity.status(HttpStatus.OK).body(verifyResetTokenResponseDTO);
  }

  /**
   * Resets the password with the code sent by e-mail. The code only counts for the user of {@code
   * email}, and attempts are limited per e-mail and per IP like the other code checks.
   */
  @PostMapping("/reset-password")
  public ResponseEntity<ResponseDTO<AuthDTO>> resetPasswordWithEmail(
      @RequestBody @Valid ResetPasswordWithCodeRequestDTO resetPasswordRequestDTO,
      HttpServletRequest request) {
    rateLimiter.requireCodeAttemptAllowed(resetPasswordRequestDTO.email(), request.getRemoteAddr());
    ResponseDTO<AuthDTO> resetPasswordResponseDTO =
        authService.resetPasswordWithEmail(resetPasswordRequestDTO);
    return ResponseEntity.status(HttpStatus.OK).body(resetPasswordResponseDTO);
  }

  /**
   * @deprecated the code is the only key of this request. Use {@code POST /reset-password}. Remove
   *     once web and mobile migrate (see auth/AGENTS.md).
   */
  @Deprecated
  @PostMapping("/reset-password/{verificationToken}")
  public ResponseEntity<ResponseDTO<AuthDTO>> resetPassword(
      @RequestBody @Valid ResetPasswordRequestDTO resetPasswordRequestDTO,
      @PathVariable String verificationToken,
      HttpServletRequest request) {
    rateLimiter.requireResetPasswordAllowed(request.getRemoteAddr());
    ResponseDTO<AuthDTO> resetPasswordResponseDTO =
        authService.resetPassword(resetPasswordRequestDTO, verificationToken);
    return ResponseEntity.status(HttpStatus.OK).body(resetPasswordResponseDTO);
  }
}
