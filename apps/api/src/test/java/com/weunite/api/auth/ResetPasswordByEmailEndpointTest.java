package com.weunite.api.auth;

import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.weunite.api.common.mail.service.EmailService;
import com.weunite.api.users.domain.Athlete;
import com.weunite.api.users.repository.AthleteRepository;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.http.MediaType;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import org.springframework.transaction.annotation.Transactional;

/**
 * POST /api/auth/reset-password {email, code, newPassword}: the code only counts for the user of
 * that e-mail (the old /reset-password/{code} route located the user by the code alone).
 */
@SpringBootTest
@AutoConfigureMockMvc
@Transactional
class ResetPasswordByEmailEndpointTest {

  private static final String NEW_PASSWORD = "newPassword123@";

  @Autowired private MockMvc mockMvc;
  @Autowired private AthleteRepository athleteRepository;
  @Autowired private PasswordEncoder passwordEncoder;

  @MockBean private EmailService emailService;

  private Athlete userWithCode(String name, String code, Instant expires) {
    Athlete user =
        new Athlete(name, name, name + "@example.com", passwordEncoder.encode("OldPass1@"));
    user.setEmailVerified(true);
    user.setVerificationToken(code);
    user.setVerificationTokenExpires(expires);
    return athleteRepository.saveAndFlush(user);
  }

  private MockHttpServletRequestBuilder reset(String email, String code, String ip) {
    return post("/api/auth/reset-password")
        .with(
            request -> {
              request.setRemoteAddr(ip);
              return request;
            })
        .contentType(MediaType.APPLICATION_JSON)
        .content(
            "{\"email\":\"%s\",\"code\":\"%s\",\"newPassword\":\"%s\"}"
                .formatted(email, code, NEW_PASSWORD));
  }

  private Instant inFiveMinutes() {
    return Instant.now().plus(5, ChronoUnit.MINUTES);
  }

  @Test
  @DisplayName("Resets the password with the right e-mail and code, once")
  void resetsOnce() throws Exception {
    Athlete user = userWithCode("reset_ok", "482913", inFiveMinutes());

    mockMvc.perform(reset(user.getEmail(), "482913", "10.1.0.1")).andExpect(status().isOk());

    Athlete reloaded = athleteRepository.findById(user.getId()).orElseThrow();
    assertTrue(passwordEncoder.matches(NEW_PASSWORD, reloaded.getPassword()));
    assertNull(reloaded.getVerificationToken());
    // The code is single use.
    mockMvc
        .perform(reset(user.getEmail(), "482913", "10.1.0.1"))
        .andExpect(status().isBadRequest());
  }

  @Test
  @DisplayName("A valid code of another user does not work with someone else's e-mail")
  void codeIsBoundToTheEmail() throws Exception {
    Athlete victim = userWithCode("reset_victim", "111111", inFiveMinutes());
    Athlete other = userWithCode("reset_other", "222222", inFiveMinutes());

    mockMvc
        .perform(reset(victim.getEmail(), "222222", "10.1.0.2"))
        .andExpect(status().isBadRequest());

    Athlete reloaded = athleteRepository.findById(victim.getId()).orElseThrow();
    assertFalse(passwordEncoder.matches(NEW_PASSWORD, reloaded.getPassword()));
    // ...nor does it touch the owner of that code.
    assertFalse(
        passwordEncoder.matches(
            NEW_PASSWORD, athleteRepository.findById(other.getId()).orElseThrow().getPassword()));
  }

  @Test
  @DisplayName("A wrong, expired or unknown-email request answers 400 and changes nothing")
  void rejectsBadRequests() throws Exception {
    Athlete wrongCode = userWithCode("reset_wrong", "333333", inFiveMinutes());
    Athlete expired = userWithCode("reset_expired", "444444", Instant.now().minusSeconds(30));

    mockMvc
        .perform(reset(wrongCode.getEmail(), "999999", "10.1.0.3"))
        .andExpect(status().isBadRequest());
    mockMvc
        .perform(reset(expired.getEmail(), "444444", "10.1.0.4"))
        .andExpect(status().isBadRequest());
    mockMvc
        .perform(reset("nobody@example.com", "333333", "10.1.0.5"))
        .andExpect(status().isBadRequest());

    assertFalse(
        passwordEncoder.matches(
            NEW_PASSWORD, athleteRepository.findById(expired.getId()).orElseThrow().getPassword()));
  }

  @Test
  @DisplayName("Guessing is limited per e-mail: the 6th attempt answers 429")
  void isRateLimitedPerEmail() throws Exception {
    Athlete user = userWithCode("reset_limited", "555555", inFiveMinutes());

    for (int i = 0; i < 5; i++) {
      mockMvc
          .perform(reset(user.getEmail(), "00000" + i, "10.2.0." + i))
          .andExpect(status().isBadRequest());
    }

    // Even the right code is refused once the e-mail is throttled, from a fresh address.
    mockMvc
        .perform(reset(user.getEmail(), "555555", "10.2.9.9"))
        .andExpect(status().isTooManyRequests());
  }

  @Test
  @DisplayName("The legacy /reset-password/{code} route keeps working")
  void legacyRouteStillWorks() throws Exception {
    Athlete user = userWithCode("reset_legacy", "666666", inFiveMinutes());

    mockMvc
        .perform(
            post("/api/auth/reset-password/666666")
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"newPassword\":\"%s\"}".formatted(NEW_PASSWORD)))
        .andExpect(status().isOk());

    assertTrue(
        passwordEncoder.matches(
            NEW_PASSWORD, athleteRepository.findById(user.getId()).orElseThrow().getPassword()));
  }
}
