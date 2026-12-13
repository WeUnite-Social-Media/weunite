package com.weunite.api.performance;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

import com.weunite.api.follow.domain.Follow;
import com.weunite.api.follow.repository.FollowRepository;
import com.weunite.api.follow.service.FollowService;
import com.weunite.api.opportunities.domain.Opportunity;
import com.weunite.api.opportunities.domain.Subscriber;
import com.weunite.api.opportunities.repository.OpportunityRepository;
import com.weunite.api.opportunities.repository.SubscribersRepository;
import com.weunite.api.opportunities.service.SubscribersService;
import com.weunite.api.posts.domain.Comment;
import com.weunite.api.posts.domain.Post;
import com.weunite.api.posts.repository.CommentRepository;
import com.weunite.api.posts.repository.PostRepository;
import com.weunite.api.posts.service.CommentService;
import com.weunite.api.support.QueryCounter;
import com.weunite.api.users.domain.Athlete;
import com.weunite.api.users.domain.Company;
import com.weunite.api.users.repository.AthleteRepository;
import com.weunite.api.users.repository.CompanyRepository;
import jakarta.persistence.EntityManager;
import java.time.LocalDate;
import java.util.HashSet;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.transaction.annotation.Transactional;

/**
 * Lists whose rows each point to a user (author, follower, subscriber...) used to load that user,
 * its roles/skills and its profile with one query each. With 10 rows these endpoints ran 16 to 49
 * statements; Hibernate batch fetching (default_batch_fetch_size) loads them in a handful.
 */
@SpringBootTest(properties = "spring.jpa.properties.hibernate.generate_statistics=true")
@Transactional
class BatchFetchingQueryCountTest {

  private static final int ITEMS = 10;
  private static final long MAX_QUERIES = 12;

  @Autowired private EntityManager entityManager;
  @Autowired private AthleteRepository athleteRepository;
  @Autowired private CompanyRepository companyRepository;
  @Autowired private PostRepository postRepository;
  @Autowired private CommentRepository commentRepository;
  @Autowired private FollowRepository followRepository;
  @Autowired private OpportunityRepository opportunityRepository;
  @Autowired private SubscribersRepository subscribersRepository;
  @Autowired private CommentService commentService;
  @Autowired private FollowService followService;
  @Autowired private SubscribersService subscribersService;

  private Athlete athlete(String prefix, int i) {
    return athleteRepository.save(
        new Athlete(prefix + i, prefix + i, prefix + i + "@example.com", "p"));
  }

  @Test
  @DisplayName("GET /comment/get/{postId} loads authors in batches, not one by one")
  void commentsOfAPost() {
    Athlete owner = athlete("owner", 0);
    Post post = postRepository.save(new Post(owner, "post"));
    for (int i = 0; i < ITEMS; i++) {
      commentRepository.save(new Comment(athlete("author", i), post, "comment " + i, null));
    }
    Long postId = post.getId();

    var measured =
        QueryCounter.measure(
            entityManager, () -> commentService.getCommentsByPost(postId, null, 0, ITEMS));

    assertEquals(ITEMS, measured.result().size());
    assertTrue(measured.queries() <= MAX_QUERIES, "queries: " + measured.queries());
  }

  @Test
  @DisplayName("GET /follow/followers/{id} and /following/{id} load users in batches")
  void followersAndFollowing() {
    Athlete owner = athlete("owner", 0);
    for (int i = 0; i < ITEMS; i++) {
      Athlete other = athlete("other", i);
      followRepository.save(new Follow(other, owner));
      followRepository.save(new Follow(owner, other));
    }
    Long ownerId = owner.getId();

    var followers =
        QueryCounter.measure(entityManager, () -> followService.getFollowers(ownerId, 0, ITEMS));
    var following =
        QueryCounter.measure(entityManager, () -> followService.getFollowing(ownerId, 0, ITEMS));

    assertEquals(ITEMS, followers.result().data().size());
    assertEquals(ITEMS, following.result().data().size());
    assertTrue(followers.queries() <= MAX_QUERIES, "followers: " + followers.queries());
    assertTrue(following.queries() <= MAX_QUERIES, "following: " + following.queries());
  }

  @Test
  @DisplayName("GET /subscriber/subscribers/{opportunityId} loads athletes in batches")
  void subscribersOfAnOpportunity() {
    Company company = companyRepository.save(new Company("Club", "club", "club@example.com", "p"));
    Opportunity opportunity =
        opportunityRepository.save(
            new Opportunity(
                company,
                "Open",
                "Description",
                "Sao Paulo",
                LocalDate.now().plusDays(30),
                new HashSet<>()));
    for (int i = 0; i < ITEMS; i++) {
      subscribersRepository.save(new Subscriber(athlete("athlete", i), opportunity));
    }
    Long companyId = company.getId();
    Long opportunityId = opportunity.getId();

    var measured =
        QueryCounter.measure(
            entityManager,
            () ->
                subscribersService.getSubscribersByOpportunity(companyId, opportunityId, 0, ITEMS));

    assertEquals(ITEMS, measured.result().size());
    assertTrue(measured.queries() <= MAX_QUERIES, "queries: " + measured.queries());
  }

  @Test
  @DisplayName("GET /subscriber/athlete/{id} loads opportunities and companies in batches")
  void subscriptionsOfAnAthlete() {
    Company company = companyRepository.save(new Company("Club", "club", "club@example.com", "p"));
    Athlete athlete = athlete("athlete", 0);
    for (int i = 0; i < ITEMS; i++) {
      Opportunity opportunity =
          opportunityRepository.save(
              new Opportunity(
                  company,
                  "Open " + i,
                  "Description",
                  "Sao Paulo",
                  LocalDate.now().plusDays(30),
                  new HashSet<>()));
      subscribersRepository.save(new Subscriber(athlete, opportunity));
    }
    Long athleteId = athlete.getId();

    var measured =
        QueryCounter.measure(
            entityManager, () -> subscribersService.getSubscribersByAthlete(athleteId, 0, ITEMS));

    assertEquals(ITEMS, measured.result().size());
    assertTrue(measured.queries() <= MAX_QUERIES, "queries: " + measured.queries());
  }
}
