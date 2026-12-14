package com.weunite.api.auth.controller;

import com.weunite.api.auth.dto.*;
import com.weunite.api.auth.dto.AuthDTO;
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
