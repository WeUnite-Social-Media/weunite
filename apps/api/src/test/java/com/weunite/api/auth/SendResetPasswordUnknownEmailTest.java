package com.weunite.api.auth;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.weunite.api.common.mail.service.EmailService;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.MockMvc;

/**
 * Regression: POST /api/auth/send-reset-password with an unknown e-mail answered HTTP 500 ("marked
 * as rollback-only") because the user lookup threw inside the service transaction and the service
 * caught it. This class is deliberately NOT {@code @Transactional}: inside a test-managed
 * transaction the commit never happens and the bug would not show.
 */
@SpringBootTest
@AutoConfigureMockMvc
class SendResetPasswordUnknownEmailTest {

  @Autowired private MockMvc mockMvc;

  @MockBean private EmailService emailService;

  @Test
  @DisplayName("an unknown e-mail gets the generic success answer and no e-mail is sent")
  void unknownEmailGetsGenericAnswer() throws Exception {
    mockMvc
        .perform(
            post("/api/auth/send-reset-password")
                .with(
                    request -> {
                      request.setRemoteAddr("10.9.0.1");
                      return request;
                    })
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"email\":\"nobody.at.all@example.com\"}"))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.message").value("Código enviado!"));

    verify(emailService, never()).sendPasswordResetRequestEmail(anyString(), any());
  }
}
