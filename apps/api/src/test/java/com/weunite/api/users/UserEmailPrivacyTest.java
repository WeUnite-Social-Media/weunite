package com.weunite.api.users;

import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.weunite.api.opportunities.domain.Opportunity;
import com.weunite.api.opportunities.domain.Subscriber;
import com.weunite.api.opportunities.repository.OpportunityRepository;
import com.weunite.api.opportunities.repository.SubscribersRepository;
import com.weunite.api.posts.domain.Comment;
import com.weunite.api.posts.domain.Post;
import com.weunite.api.posts.repository.CommentRepository;
import com.weunite.api.posts.repository.PostRepository;
import com.weunite.api.users.domain.Athlete;
import com.weunite.api.users.domain.Company;
import com.weunite.api.users.repository.AthleteRepository;
import com.weunite.api.users.repository.CompanyRepository;
import java.time.LocalDate;
import java.util.HashSet;
import java.util.List;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.RequestPostProcessor;
import org.springframework.transaction.annotation.Transactional;

/**
 * A user's e-mail is personal data: the public profile, the user search and the author of every
 * post/comment used to hand it to anyone, logged in or not.
 */
@SpringBootTest
@AutoConfigureMockMvc
@Transactional
class UserEmailPrivacyTest {

  private static final String OWNER_EMAIL = "owner.private@example.com";
  private static final String PASSWORD = "Secret123@";

  @Autowired private MockMvc mockMvc;
  @Autowired private AthleteRepository athleteRepository;
  @Autowired private CompanyRepository companyRepository;
  @Autowired private PostRepository postRepository;
  @Autowired private CommentRepository commentRepository;
  @Autowired private OpportunityRepository opportunityRepository;
  @Autowired private SubscribersRepository subscribersRepository;
  @Autowired private PasswordEncoder passwordEncoder;

  private Athlete owner;
  private Athlete stranger;
  private Company club;
  private Post post;
  private Opportunity opportunity;

  @BeforeEach
  void seed() {
    owner = new Athlete("Owner", "email_owner", OWNER_EMAIL, passwordEncoder.encode(PASSWORD));
    owner.setEmailVerified(true);
    owner = athleteRepository.saveAndFlush(owner);
    stranger =
        athleteRepository.saveAndFlush(
            new Athlete("Stranger", "email_stranger", "stranger@example.com", "p"));
    club =
        companyRepository.saveAndFlush(new Company("Club", "email_club", "club@example.com", "p"));
    post = postRepository.saveAndFlush(new Post(owner, "hello"));
    commentRepository.saveAndFlush(new Comment(owner, post, "my comment", null));
    opportunity =
        opportunityRepository.saveAndFlush(
            new Opportunity(
                club,
                "Open",
                "Description",
                "Sao Paulo",
                LocalDate.now().plusDays(30),
                new HashSet<>()));
    subscribersRepository.saveAndFlush(new Subscriber(owner, opportunity));
  }

  private RequestPostProcessor as(long userId, String... roles) {
    return jwt()
        .jwt(token -> token.claim("id", String.valueOf(userId)).claim("role", List.of(roles)));
  }

  @Test
  @DisplayName("An anonymous visitor does not get the e-mail on the public profile")
  void anonymousProfile() throws Exception {
    mockMvc
        .perform(get("/api/user/username/email_owner"))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.username").value("email_owner"))
        .andExpect(jsonPath("$.data.email").value(""));
    mockMvc
        .perform(get("/api/user/id/" + owner.getId()))
        .andExpect(jsonPath("$.data.email").value(""));
  }

  @Test
  @DisplayName("The user search does not return e-mails")
  void search() throws Exception {
    mockMvc
        .perform(get("/api/user/search").param("query", "email_owner"))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data[0].email").value(""));
  }

  @Test
  @DisplayName("The author of a comment does not carry the e-mail")
  void commentAuthor() throws Exception {
    mockMvc
        .perform(get("/api/comment/get/" + post.getId()))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$[0].user.username").value("email_owner"))
        .andExpect(jsonPath("$[0].user.email").value(""));
  }

  @Test
  @DisplayName("Another logged-in user does not get it either")
  void otherUser() throws Exception {
    mockMvc
        .perform(get("/api/user/username/email_owner").with(as(stranger.getId(), "ATHLETE")))
        .andExpect(jsonPath("$.data.email").value(""));
  }

  @Test
  @DisplayName("The user sees their own e-mail")
  void self() throws Exception {
    mockMvc
        .perform(get("/api/user/username/email_owner").with(as(owner.getId(), "ATHLETE")))
        .andExpect(jsonPath("$.data.email").value(OWNER_EMAIL));
  }

  @Test
  @DisplayName("An admin sees the e-mails (moderation)")
  void admin() throws Exception {
    mockMvc
        .perform(get("/api/user/username/email_owner").with(as(stranger.getId(), "ADMIN")))
        .andExpect(jsonPath("$.data.email").value(OWNER_EMAIL));
  }

  @Test
  @DisplayName("The club that owns an opportunity still sees its applicants' e-mails")
  void clubSeesApplicantEmails() throws Exception {
    mockMvc
        .perform(
            get("/api/subscriber/subscribers/" + opportunity.getId())
                .with(as(club.getId(), "COMPANY")))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$[0].athlete.email").value(OWNER_EMAIL));
  }

  @Test
  @DisplayName("The login response still carries the user's own e-mail")
  void loginKeepsOwnEmail() throws Exception {
    mockMvc
        .perform(
            post("/api/auth/login")
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"username\":\"email_owner\",\"password\":\"%s\"}".formatted(PASSWORD)))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.user.email").value(OWNER_EMAIL));
  }
}
