package com.weunite.api.performance;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

import ch.qos.logback.classic.Level;
import ch.qos.logback.classic.Logger;
import ch.qos.logback.classic.spi.ILoggingEvent;
import ch.qos.logback.core.read.ListAppender;
import com.weunite.api.opportunities.domain.Opportunity;
import com.weunite.api.opportunities.domain.SavedOpportunity;
import com.weunite.api.opportunities.domain.Skill;
import com.weunite.api.opportunities.domain.Subscriber;
import com.weunite.api.opportunities.dto.OpportunityDTO;
import com.weunite.api.opportunities.repository.OpportunityRepository;
import com.weunite.api.opportunities.repository.SavedOpportunityRepository;
import com.weunite.api.opportunities.repository.SkillRepository;
import com.weunite.api.opportunities.repository.SubscribersRepository;
import com.weunite.api.opportunities.service.OpportunityService;
import com.weunite.api.opportunities.service.SavedOpportunityService;
import com.weunite.api.opportunities.service.SubscribersService;
import com.weunite.api.support.QueryCounter;
import com.weunite.api.users.domain.Athlete;
import com.weunite.api.users.domain.Company;
import com.weunite.api.users.repository.AthleteRepository;
import com.weunite.api.users.repository.CompanyRepository;
import jakarta.persistence.EntityManager;
import java.time.LocalDate;
import java.util.HashSet;
import java.util.List;
import java.util.Set;
import java.util.stream.Collectors;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.transaction.annotation.Transactional;

/**
 * Paged listings used to join-fetch collections (skills, subscribers, roles). Hibernate cannot
 * apply LIMIT in SQL on a collection fetch (HHH90003004), so it loaded EVERY row and paged in
 * memory. These tests fail while that warning is logged and check that paging still partitions the
 * rows correctly.
 */
@SpringBootTest(properties = "spring.jpa.properties.hibernate.generate_statistics=true")
@Transactional
class PagedListingsFetchTest {

  private static final int TOTAL = 25;
  private static final int PAGE = 10;

  @Autowired private EntityManager entityManager;
  @Autowired private CompanyRepository companyRepository;
  @Autowired private AthleteRepository athleteRepository;
  @Autowired private SkillRepository skillRepository;
  @Autowired private OpportunityRepository opportunityRepository;
  @Autowired private SubscribersRepository subscribersRepository;
  @Autowired private SavedOpportunityRepository savedOpportunityRepository;
  @Autowired private OpportunityService opportunityService;
  @Autowired private SubscribersService subscribersService;
  @Autowired private SavedOpportunityService savedOpportunityService;

  private final ListAppender<ILoggingEvent> logs = new ListAppender<>();
  private Logger hibernateQueryLogger;

  private Company company;
  private Athlete athlete;
  private Opportunity firstOpportunity;

  @BeforeEach
  void captureHibernateWarnings() throws InterruptedException {
    hibernateQueryLogger = (Logger) LoggerFactory.getLogger("org.hibernate.orm.query");
    hibernateQueryLogger.setLevel(Level.WARN);
    logs.start();
    hibernateQueryLogger.addAppender(logs);
    seed();
  }

  @AfterEach
  void release() {
    hibernateQueryLogger.detachAppender(logs);
    logs.stop();
  }

  private void seed() throws InterruptedException {
    company = companyRepository.save(new Company("Club", "club", "club@example.com", "p"));
    athlete = athleteRepository.save(new Athlete("Athlete", "athlete", "athlete@example.com", "p"));
    Skill speed = skillRepository.save(new Skill("Speed"));
    Skill passing = skillRepository.save(new Skill("Passing"));
    for (int i = 0; i < TOTAL; i++) {
      Opportunity opportunity =
          opportunityRepository.save(
              new Opportunity(
                  company,
                  "Opportunity " + i,
                  "Description",
                  "Sao Paulo",
                  LocalDate.now().plusDays(30),
                  new HashSet<>(Set.of(speed, passing))));
      if (firstOpportunity == null) {
        firstOpportunity = opportunity;
      }
      subscribersRepository.save(new Subscriber(athlete, opportunity));
      subscribersRepository.save(
          new Subscriber(
              athleteRepository.save(
                  new Athlete("Other" + i, "other" + i, "other" + i + "@example.com", "p")),
              opportunity));
      savedOpportunityRepository.save(new SavedOpportunity(athlete, opportunity));
      entityManager.flush();
      Thread.sleep(3); // distinct createdAt/savedAt so the ordering is well defined
    }
  }

  private void assertNotPagedInMemory() {
    assertFalse(
        logs.list.stream().anyMatch(event -> event.getFormattedMessage().contains("HHH90003004")),
        "Hibernate paged a collection fetch in memory (loads every row)");
  }

  private static <T> void assertPagesPartitionTheRows(List<List<T>> pages, int expectedTotal) {
    assertEquals(PAGE, pages.get(0).size());
    assertEquals(PAGE, pages.get(1).size());
    assertEquals(expectedTotal - 2 * PAGE, pages.get(2).size());
    assertEquals(
        expectedTotal, pages.stream().flatMap(List::stream).collect(Collectors.toSet()).size());
  }

  @Test
  @DisplayName("GET /opportunities/get pages in SQL and keeps skills/subscribers")
  void opportunities() {
    var first =
        QueryCounter.measure(entityManager, () -> opportunityService.getOpportunities(0, PAGE));

    assertNotPagedInMemory();
    assertTrue(first.queries() <= 8, "queries: " + first.queries());
    assertEquals(
        2, first.result().get(0).skills().size(), "skills must still be present in the DTO");
    assertPagesPartitionTheRows(
        List.of(
            ids(opportunityService.getOpportunities(0, PAGE)),
            ids(opportunityService.getOpportunities(1, PAGE)),
            ids(opportunityService.getOpportunities(2, PAGE))),
        TOTAL);
    // newest first
    assertEquals(
        "Opportunity " + (TOTAL - 1), opportunityService.getOpportunities(0, PAGE).get(0).title());
  }

  @Test
  @DisplayName("GET /opportunities/get/company/{id} pages in SQL")
  void companyOpportunities() {
    Long companyId = company.getId();
    var first =
        QueryCounter.measure(
            entityManager,
            () -> opportunityService.getOpportunitiesByCompanyId(companyId, 0, PAGE));

    assertNotPagedInMemory();
    assertTrue(first.queries() <= 8, "queries: " + first.queries());
    assertPagesPartitionTheRows(
        List.of(
            ids(opportunityService.getOpportunitiesByCompanyId(companyId, 0, PAGE)),
            ids(opportunityService.getOpportunitiesByCompanyId(companyId, 1, PAGE)),
            ids(opportunityService.getOpportunitiesByCompanyId(companyId, 2, PAGE))),
        TOTAL);
  }

  @Test
  @DisplayName("GET /subscriber/subscribers/{opportunityId} pages in SQL")
  void subscribersOfAnOpportunity() {
    // 2 subscribers on an opportunity; page size 1 must still page in SQL
    Long companyId = company.getId();
    Long opportunityId = firstOpportunity.getId();
    var first =
        QueryCounter.measure(
            entityManager,
            () -> subscribersService.getSubscribersByOpportunity(companyId, opportunityId, 0, 1));

    assertNotPagedInMemory();
    assertEquals(1, first.result().size());
    assertEquals(
        2,
        subscribersService.getSubscribersByOpportunity(companyId, opportunityId, 0, PAGE).size());
  }

  @Test
  @DisplayName("GET /subscriber/athlete/{id} pages in SQL")
  void subscriptionsOfAnAthlete() {
    Long athleteId = athlete.getId();
    var first =
        QueryCounter.measure(
            entityManager, () -> subscribersService.getSubscribersByAthlete(athleteId, 0, PAGE));

    assertNotPagedInMemory();
    assertTrue(first.queries() <= 12, "queries: " + first.queries());
    assertPagesPartitionTheRows(
        List.of(
            subscribersService.getSubscribersByAthlete(athleteId, 0, PAGE).stream()
                .map(s -> s.id())
                .toList(),
            subscribersService.getSubscribersByAthlete(athleteId, 1, PAGE).stream()
                .map(s -> s.id())
                .toList(),
            subscribersService.getSubscribersByAthlete(athleteId, 2, PAGE).stream()
                .map(s -> s.id())
                .toList()),
        TOTAL);
  }

  @Test
  @DisplayName("GET /saved-opportunities/athlete/{id} pages in SQL")
  void savedOpportunities() {
    Long athleteId = athlete.getId();
    var first =
        QueryCounter.measure(
            entityManager,
            () -> savedOpportunityService.getSavedOpportunitiesByAthlete(athleteId, 0, PAGE));

    assertNotPagedInMemory();
    assertTrue(first.queries() <= 8, "queries: " + first.queries());
    assertPagesPartitionTheRows(
        List.of(
            savedOpportunityService.getSavedOpportunitiesByAthlete(athleteId, 0, PAGE).stream()
                .map(s -> s.id())
                .toList(),
            savedOpportunityService.getSavedOpportunitiesByAthlete(athleteId, 1, PAGE).stream()
                .map(s -> s.id())
                .toList(),
            savedOpportunityService.getSavedOpportunitiesByAthlete(athleteId, 2, PAGE).stream()
                .map(s -> s.id())
                .toList()),
        TOTAL);
  }

  private static List<Long> ids(List<OpportunityDTO> opportunities) {
    return opportunities.stream().map(OpportunityDTO::id).toList();
  }
}
