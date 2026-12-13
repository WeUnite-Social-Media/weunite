package com.weunite.api.auth.service;

import com.weunite.api.auth.dto.AuthDTO;
import com.weunite.api.auth.dto.LoginRequestDTO;
import com.weunite.api.auth.dto.ResetPasswordRequestDTO;
import com.weunite.api.auth.dto.ResetPasswordWithCodeRequestDTO;
import com.weunite.api.auth.dto.SendResetPasswordRequestDTO;
import com.weunite.api.auth.dto.VerifyEmailRequestDTO;
import com.weunite.api.auth.dto.VerifyResetTokenRequestDTO;
import com.weunite.api.auth.exception.ExpiredTokenException;
import com.weunite.api.auth.exception.InvalidTokenException;
import com.weunite.api.auth.exception.NotVerifiedEmailException;
import com.weunite.api.auth.mapper.AuthMapper;
import com.weunite.api.common.exception.ForbiddenException;
import com.weunite.api.common.exception.UnauthorizedException;
import com.weunite.api.common.mail.service.EmailService;
import com.weunite.api.common.response.ResponseDTO;
import com.weunite.api.common.security.service.JwtService;
import com.weunite.api.users.domain.User;
import com.weunite.api.users.dto.CreateUserRequestDTO;
import com.weunite.api.users.exception.UserNotFoundException;
import com.weunite.api.users.service.UserService;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.time.Instant;
import java.time.ZoneId;
import java.time.format.DateTimeFormatter;
import java.util.Locale;
import java.util.Optional;
import java.util.UUID;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class AuthService {

  private static final String INVALID_CREDENTIALS_MESSAGE = "Usuário ou senha inválidos";
  private static final ZoneId BRAZIL_ZONE_ID = ZoneId.of("America/Sao_Paulo");
  private static final Locale BRAZIL_LOCALE = new Locale("pt", "BR");
  private static final DateTimeFormatter SUSPENSION_DATE_FORMATTER =
      DateTimeFormatter.ofPattern("dd 'de' MMMM 'de' yyyy 'às' HH:mm", BRAZIL_LOCALE);

  private final UserService userService;
  private final PasswordEncoder passwordEncoder;
  private final AuthMapper authMapper;
  private final JwtService jwtService;
  private final EmailService emailService;

  /**
   * A valid hash of a random password, compared against when the username does not exist so that an
   * unknown user costs as much time as a wrong password.
   */
  private volatile String unknownUserPasswordHash;

  public AuthService(
      UserService userService,
      PasswordEncoder passwordEncoder,
      AuthMapper authMapper,
      JwtService jwtService,
      EmailService emailService) {
    this.userService = userService;
    this.passwordEncoder = passwordEncoder;
    this.authMapper = authMapper;
    this.jwtService = jwtService;
    this.emailService = emailService;
  }

  @Transactional
  public ResponseDTO<AuthDTO> login(LoginRequestDTO requestDTO) {
    User user;
    try {
      user = userService.findUserEntityByUsername(requestDTO.username());
    } catch (UserNotFoundException exception) {
      // Same answer and cost as a wrong password: the response must not reveal that the user
      // does not exist.
      passwordEncoder.matches(requestDTO.password(), unknownUserPasswordHash());
      throw new UnauthorizedException(INVALID_CREDENTIALS_MESSAGE);
    }

    if (!passwordEncoder.matches(requestDTO.password(), user.getPassword())) {
      throw new UnauthorizedException(INVALID_CREDENTIALS_MESSAGE);
    }

    if (!user.isEmailVerified()) {
      throw new NotVerifiedEmailException("Verifique seu email para fazer login");
    }

    ensureUserCanLogin(user);

    String jwtValue = jwtService.generateToken(user);
    Long expiresIn = jwtService.getDefaultTokenExpirationTime();

    return authMapper.toResponseDTO("Login realizado com sucesso!", user, jwtValue, expiresIn);
  }

  private String unknownUserPasswordHash() {
    String hash = unknownUserPasswordHash;
    if (hash == null) {
      hash = passwordEncoder.encode(UUID.randomUUID().toString());
      unknownUserPasswordHash = hash;
    }
    return hash;
  }

  @Transactional
  public ResponseDTO<AuthDTO> signUp(CreateUserRequestDTO requestDTO) {
    User newUser = userService.createUser(requestDTO);

    emailService.sendVerificationEmailAsync(requestDTO.email(), newUser.getVerificationToken());

    return authMapper.toResponseDTO("Cadastro concluído! Verifique seu email", newUser);
  }

  @Transactional
  public ResponseDTO<AuthDTO> verifyEmail(VerifyEmailRequestDTO requestDTO, String email) {
    User user = findUserByEmailHidingAbsence(email);

    requireValidToken(user, requestDTO.verificationToken());

    userService.verifyUserEmail(user);

    String jwtValue = jwtService.generateToken(user);
    Long expiresIn = jwtService.getDefaultTokenExpirationTime();

    emailService.sendWelcomeEmail(user.getEmail(), user.getName());
    return authMapper.toResponseDTO("Email verificado com sucesso!", user, jwtValue, expiresIn);
  }

  @Transactional
  public ResponseDTO<AuthDTO> sendResetPassword(SendResetPasswordRequestDTO requestDTO) {
    // Same answer whether or not the e-mail belongs to an account (or to a verified one), so this
    // endpoint cannot be used to discover registered addresses. The code only goes out when there
    // is a verified account to receive it.
    Optional<User> user = findUserByEmail(requestDTO.email());
    if (user.isPresent() && user.get().isEmailVerified()) {
      userService.generateAndSetToken(user.get());
      emailService.sendPasswordResetRequestEmail(
          requestDTO.email(), user.get().getVerificationToken());
    }

    return authMapper.toResponseDTO("Código enviado!");
  }

  @Transactional
  public ResponseDTO<AuthDTO> verifyResetPasswordToken(
      VerifyResetTokenRequestDTO requestDTO, String email) {
    User user = findUserByEmailHidingAbsence(email);

    requireValidToken(user, requestDTO.verificationToken());

    return authMapper.toResponseDTO("Código verificado!");
  }

  /**
   * Resets the password of the user of [requestDTO.email()] when the code matches that user's
   * pending code (constant-time compare), is still valid and has not been used. An unknown e-mail
   * is indistinguishable from a wrong code.
   */
  @Transactional
  public ResponseDTO<AuthDTO> resetPasswordWithEmail(ResetPasswordWithCodeRequestDTO requestDTO) {
    User user = findUserByEmailHidingAbsence(requestDTO.email());
    requireValidToken(user, requestDTO.code());

    user.setPassword(passwordEncoder.encode(requestDTO.newPassword()));
    user.setVerificationToken(null);
    user.setVerificationTokenExpires(null);

    emailService.sendPasswordResetSuccessEmail(user.getEmail());
    return authMapper.toResponseDTO("Senha redefinida!");
  }

  /**
   * @deprecated finds the user by the code alone; use {@link #resetPasswordWithEmail}. Kept until
   *     web and mobile migrate.
   */
  @Deprecated
  @Transactional
  public ResponseDTO<AuthDTO> resetPassword(
      ResetPasswordRequestDTO requestDTO, String verificationToken) {
    User user = userService.findUserByVerificationToken(verificationToken);
    requireNotExpired(user);

    user.setPassword(passwordEncoder.encode(requestDTO.newPassword()));
    user.setVerificationToken(null);
    user.setVerificationTokenExpires(null);

    emailService.sendPasswordResetSuccessEmail(user.getEmail());
    return authMapper.toResponseDTO("Senha redefinida!");
  }

  private Optional<User> findUserByEmail(String email) {
    try {
      return Optional.of(userService.findUserEntityByEmail(email));
    } catch (UserNotFoundException exception) {
      return Optional.empty();
    }
  }

  /** An unknown e-mail looks exactly like a wrong code, not like a missing account. */
  private User findUserByEmailHidingAbsence(String email) {
    return findUserByEmail(email).orElseThrow(InvalidTokenException::new);
  }

  /**
   * The pending code must exist, match (compared in constant time) and still be inside its validity
   * window.
   */
  private void requireValidToken(User user, String providedToken) {
    String storedToken = user.getVerificationToken();
    if (storedToken == null
        || providedToken == null
        || !MessageDigest.isEqual(
            storedToken.getBytes(StandardCharsets.UTF_8),
            providedToken.getBytes(StandardCharsets.UTF_8))) {
      throw new InvalidTokenException();
    }

    requireNotExpired(user);
  }

  /** A code without an expiry is treated as expired: it could never have been issued by us. */
  private void requireNotExpired(User user) {
    Instant expires = user.getVerificationTokenExpires();
    if (expires == null || !expires.isAfter(Instant.now())) {
      throw new ExpiredTokenException();
    }
  }

  private void ensureUserCanLogin(User user) {
    if (user.isBanned()) {
      throw new ForbiddenException("Sua conta foi banida permanentemente da plataforma");
    }

    if (!user.isSuspended()) {
      return;
    }

    Instant suspendedUntil = user.getSuspendedUntil();
    if (suspendedUntil != null && Instant.now().isBefore(suspendedUntil)) {
      throw new ForbiddenException(
          String.format("Sua conta está suspensa até %s", formatSuspensionDate(suspendedUntil)));
    }

    user.setSuspended(false);
    user.setSuspendedUntil(null);
    user.setSuspensionReason(null);
  }

  private String formatSuspensionDate(Instant suspendedUntil) {
    return suspendedUntil.atZone(BRAZIL_ZONE_ID).format(SUSPENSION_DATE_FORMATTER);
  }
}
