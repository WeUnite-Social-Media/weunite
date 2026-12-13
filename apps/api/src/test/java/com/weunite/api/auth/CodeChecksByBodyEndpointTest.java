package com.weunite.api.auth;

import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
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
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import org.springframework.transaction.annotation.Transactional;

/**
 * POST /api/auth/verify-email and /api/auth/verify-reset-token with {email, code}: the e-mail no
 * longer travels in the path (URL logs, history, Referer), and the code only counts for the user of
 * that e-mail.
 */
@SpringBootTest
@AutoConfigureMockMvc
@Transactional
class CodeChecksByBodyEndpointTest {

  @Autowired private MockMvc mockMvc;
  @Autowired private AthleteRepository athleteRepository;

  @MockBean private EmailService emailService;

  private Athlete user(String name, String code, Instant expires, boolean verified) {
    Athlete user = new Athlete(name, name, name + "@example.com", "p");
    user.setEmailVerified(verified);
    user.setVerificationToken(code);
    user.setVerificationTokenExpires(expires);
    return athleteRepository.saveAndFlush(user);
  }

  private Instant inFiveMinutes() {
    return Instant.now().plus(5, ChronoUnit.MINUTES);
  }

  private MockHttpServletRequestBuilder call(String path, String email, String code, String ip) {
    return post(path)
        .with(
            request -> {
              request.setRemoteAddr(ip);
              return request;
            })
        .contentType(MediaType.APPLICATION_JSON)
        .content("{\"email\":\"%s\",\"code\":\"%s\"}".formatted(email, code));
  }

  // ---- verify-email ----

  @Test
  @DisplayName("verify-email verifies the account once and returns the session")
  void verifyEmailOnce() throws Exception {
    Athlete user = user("code_verify", "482913", inFiveMinutes(), false);

    mockMvc
        .perform(call("/api/auth/verify-email", user.getEmail(), "482913", "10.3.0.1"))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.jwt").isNotEmpty())
        .andExpect(jsonPath("$.data.user.email").value(user.getEmail()));

    Athlete reloaded = athleteRepository.findById(user.getId()).orElseThrow();
    assertTrue(reloaded.isEmailVerified());
    assertNull(reloaded.getVerificationToken());
    mockMvc
        .perform(call("/api/auth/verify-email", user.getEmail(), "482913", "10.3.0.1"))
        .andExpect(status().isBadRequest());
  }

  @Test
  @DisplayName(
      "verify-email: another user's code, a wrong code and an unknown e-mail look the same")
  void verifyEmailRejectionsAreIndistinguishable() throws Exception {
    Athlete victim = user("code_victim", "111111", inFiveMinutes(), false);
    user("code_other", "222222", inFiveMinutes(), false);

    String otherUsersCode =
        mockMvc
            .perform(call("/api/auth/verify-email", victim.getEmail(), "222222", "10.3.0.2"))
            .andExpect(status().isBadRequest())
            .andReturn()
            .getResponse()
            .getContentAsString();
    String wrongCode =
        mockMvc
            .perform(call("/api/auth/verify-email", victim.getEmail(), "999999", "10.3.0.3"))
            .andExpect(status().isBadRequest())
            .andReturn()
            .getResponse()
            .getContentAsString();
    String unknownEmail =
        mockMvc
            .perform(call("/api/auth/verify-email", "nobody@example.com", "111111", "10.3.0.4"))
            .andExpect(status().isBadRequest())
            .andReturn()
            .getResponse()
            .getContentAsString();

    // Same message and error code (the timestamp in the body is the only thing that differs).
    assertTrue(
        withoutTimestamp(otherUsersCode).equals(withoutTimestamp(wrongCode))
            && withoutTimestamp(wrongCode).equals(withoutTimestamp(unknownEmail)));
    assertFalse(athleteRepository.findById(victim.getId()).orElseThrow().isEmailVerified());
  }

  @Test
  @DisplayName("verify-email rejects an expired code and throttles guesses per e-mail")
  void verifyEmailExpiredAndThrottled() throws Exception {
    Athlete expired = user("code_expired", "444444", Instant.now().minusSeconds(30), false);
    mockMvc
        .perform(call("/api/auth/verify-email", expired.getEmail(), "444444", "10.3.0.5"))
        .andExpect(status().isBadRequest())
        .andExpect(jsonPath("$.message").value("Token expirado"));

    Athlete target = user("code_limited", "555555", inFiveMinutes(), false);
    for (int i = 0; i < 5; i++) {
      mockMvc
          .perform(call("/api/auth/verify-email", target.getEmail(), "00000" + i, "10.4.0." + i))
          .andExpect(status().isBadRequest());
    }
    mockMvc
        .perform(call("/api/auth/verify-email", target.getEmail(), "555555", "10.4.9.9"))
        .andExpect(status().isTooManyRequests());
  }

  @Test
  @DisplayName("The legacy /verify-email/{email} route keeps working")
  void verifyEmailLegacyRoute() throws Exception {
    Athlete user = user("code_legacy", "666666", inFiveMinutes(), false);

    mockMvc
        .perform(
            post("/api/auth/verify-email/" + user.getEmail())
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"verificationToken\":\"666666\"}"))
        .andExpect(status().isOk());
  }

  // ---- verify-reset-token ----

  @Test
  @DisplayName("verify-reset-token accepts the user's own valid code (and does not consume it)")
  void verifyResetTokenOk() throws Exception {
    Athlete user = user("reset_verify", "123456", inFiveMinutes(), true);

    mockMvc
        .perform(call("/api/auth/verify-reset-token", user.getEmail(), "123456", "10.5.0.1"))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.message").value("Código verificado!"));
    // The code stays valid for the final reset step.
    assertTrue(
        athleteRepository.findById(user.getId()).orElseThrow().getVerificationToken() != null);
  }

  @Test
  @DisplayName("verify-reset-token: wrong code, another user's code and unknown e-mail are 400")
  void verifyResetTokenRejections() throws Exception {
    Athlete victim = user("reset_victim2", "777777", inFiveMinutes(), true);
    user("reset_other2", "888888", inFiveMinutes(), true);
    Athlete expired = user("reset_expired2", "999999", Instant.now().minusSeconds(30), true);

    mockMvc
        .perform(call("/api/auth/verify-reset-token", victim.getEmail(), "888888", "10.5.0.2"))
        .andExpect(status().isBadRequest());
    mockMvc
        .perform(call("/api/auth/verify-reset-token", victim.getEmail(), "000000", "10.5.0.3"))
        .andExpect(status().isBadRequest());
    mockMvc
        .perform(call("/api/auth/verify-reset-token", "nobody@example.com", "777777", "10.5.0.4"))
        .andExpect(status().isBadRequest());
    mockMvc
        .perform(call("/api/auth/verify-reset-token", expired.getEmail(), "999999", "10.5.0.5"))
        .andExpect(status().isBadRequest());
  }

  @Test
  @DisplayName("The legacy /verify-reset-token/{email} route keeps working")
  void verifyResetTokenLegacyRoute() throws Exception {
    Athlete user = user("reset_legacy2", "135790", inFiveMinutes(), true);

    mockMvc
        .perform(
            post("/api/auth/verify-reset-token/" + user.getEmail())
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"verificationToken\":\"135790\"}"))
        .andExpect(status().isOk());
  }

  private static String withoutTimestamp(String body) {
    return body.replaceAll(",?\s*\"timestamp\"\s*:\s*\"[^\"]*\"", "");
  }
}
