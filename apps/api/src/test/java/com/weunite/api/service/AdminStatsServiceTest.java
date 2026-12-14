package com.weunite.api.service;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.weunite.api.admin.stats.dto.AdminStatsDTO;
import com.weunite.api.admin.stats.dto.DashboardActivityDTO;
import com.weunite.api.admin.stats.dto.OpportunityByCategoryDTO;
import com.weunite.api.admin.stats.dto.OpportunityCategoryWithSkillsDTO;
import com.weunite.api.admin.stats.dto.OpportunitySkillDTO;
import com.weunite.api.admin.stats.service.AdminStatsService;
import com.weunite.api.common.time.BusinessDate;
import com.weunite.api.opportunities.repository.OpportunityRepository;
import com.weunite.api.opportunities.repository.OpportunitySkillCountProjection;
import com.weunite.api.opportunities.repository.OpportunitySkillPairProjection;
import com.weunite.api.posts.repository.PostRepository;
import com.weunite.api.users.repository.UserRepository;
import java.time.Clock;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.List;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

@ExtendWith(MockitoExtension.class)
class AdminStatsServiceTest {

  @Mock private PostRepository postRepository;
  @Mock private OpportunityRepository opportunityRepository;
  @Mock private UserRepository userRepository;

  @InjectMocks private AdminStatsService adminStatsService;

  @AfterEach
  void restoreClock() {
    BusinessDate.useClockForTesting(null);
  }

  @Test
  @DisplayName("Should build the current month window in Sao Paulo time, not in the JVM zone")
  void dashboardActivityUsesSaoPauloMonthAtUtcMonthBoundary() {
    // 2026-12-01T02:00Z is still 2026-11-30 23:00 in Sao Paulo: November is the current month.
    BusinessDate.useClockForTesting(
        Clock.fixed(Instant.parse("2026-12-01T02:00:00Z"), ZoneOffset.UTC));

    adminStatsService.getDashboardActivity(1);

    ArgumentCaptor<Instant> start = ArgumentCaptor.forClass(Instant.class);
    ArgumentCaptor<Instant> end = ArgumentCaptor.forClass(Instant.class);
    verify(postRepository).countPostsBetweenDates(start.capture(), end.capture());
    assertEquals(Instant.parse("2026-11-01T03:00:00Z"), start.getValue());
    assertEquals(Instant.parse("2026-12-01T03:00:00Z"), end.getValue());
  }

  @Test
  @DisplayName("Should compare against the previous Sao Paulo month in admin stats")
  void adminStatsUsesSaoPauloPreviousMonthAtUtcMonthBoundary() {
    BusinessDate.useClockForTesting(
        Clock.fixed(Instant.parse("2026-12-01T02:00:00Z"), ZoneOffset.UTC));

    adminStatsService.getAdminStats();

    ArgumentCaptor<Instant> start = ArgumentCaptor.forClass(Instant.class);
    ArgumentCaptor<Instant> end = ArgumentCaptor.forClass(Instant.class);
    verify(postRepository).countPostsBetweenDates(start.capture(), end.capture());
    // Previous month relative to November (Sao Paulo) is October.
    assertEquals(Instant.parse("2026-10-01T03:00:00Z"), start.getValue());
    assertEquals(Instant.parse("2026-11-01T03:00:00Z"), end.getValue());
  }

  @Test
  @DisplayName("Should calculate previous month engagement from previous month data")
  void getAdminStatsUsesPreviousMonthData() {
    when(postRepository.count()).thenReturn(100L);
    when(opportunityRepository.count()).thenReturn(25L);
    when(userRepository.countActiveUsersByPostActivity(any(Instant.class))).thenReturn(5L);
    when(postRepository.countTotalLikes()).thenReturn(50L);
    when(postRepository.countTotalComments()).thenReturn(25L);
    when(postRepository.countPostsBetweenDates(any(Instant.class), any(Instant.class)))
        .thenReturn(10L);
    when(opportunityRepository.countOpportunitiesBetweenDates(
            any(Instant.class), any(Instant.class)))
        .thenReturn(4L);
    when(postRepository.countLikesBetweenDates(any(Instant.class), any(Instant.class)))
        .thenReturn(12L);
    when(postRepository.countCommentsBetweenDates(any(Instant.class), any(Instant.class)))
        .thenReturn(8L);
    when(userRepository.countActiveUsersByPostActivityBetweenDates(
            any(Instant.class), any(Instant.class)))
        .thenReturn(4L);

    AdminStatsDTO result = adminStatsService.getAdminStats();

    assertEquals(15.0, result.engagementRate(), 0.0001);
    assertEquals(10L, result.previousMonth().posts());
    assertEquals(4L, result.previousMonth().opportunities());
    assertEquals(4L, result.previousMonth().activeUsers());
    assertEquals(50.0, result.previousMonth().engagementRate(), 0.0001);
  }

  @Test
  @DisplayName("Should return dashboard activity with monthly post, opportunity and user counts")
  void getDashboardActivitySuccess() {
    when(postRepository.countPostsBetweenDates(any(Instant.class), any(Instant.class)))
        .thenReturn(10L, 20L, 30L);
    when(opportunityRepository.countOpportunitiesBetweenDates(
            any(Instant.class), any(Instant.class)))
        .thenReturn(2L, 4L, 6L);
    when(userRepository.countUsersCreatedBetweenDates(any(Instant.class), any(Instant.class)))
        .thenReturn(1L, 3L, 5L);

    List<DashboardActivityDTO> result = adminStatsService.getDashboardActivity(3);

    assertEquals(3, result.size());
    assertEquals(10L, result.get(0).posts());
    assertEquals(20L, result.get(1).posts());
    assertEquals(30L, result.get(2).posts());
    assertEquals(1L, result.get(0).users());
    assertEquals(3L, result.get(1).users());
    assertEquals(5L, result.get(2).users());
    assertNotNull(result.get(0).month());
    assertFalse(result.get(0).month().isBlank());
  }

  @Test
  @DisplayName(
      "Should aggregate top opportunity skills with related skills for legacy stats endpoint")
  void getOpportunitiesWithSkillsSuccess() {
    when(opportunityRepository.findOpportunitySkillCounts())
        .thenReturn(
            List.of(skillCount("Java", 3L), skillCount("React", 1L), skillCount("Spring", 1L)));
    when(opportunityRepository.findOpportunitySkillPairCounts())
        .thenReturn(
            List.of(
                skillPair("Java", "React", 1L),
                skillPair("Java", "Spring", 1L),
                skillPair("React", "Java", 1L),
                skillPair("Spring", "Java", 1L)));

    List<OpportunityCategoryWithSkillsDTO> result = adminStatsService.getOpportunitiesWithSkills();

    assertEquals(3, result.size());
    assertEquals("Java", result.get(0).category());
    assertEquals(3L, result.get(0).count());
    assertEquals(
        List.of(new OpportunitySkillDTO("React", 1L), new OpportunitySkillDTO("Spring", 1L)),
        result.get(0).topSkills());
  }

  @Test
  @DisplayName("Should return opportunity categories with percentage based on skill distribution")
  void getOpportunitiesByCategorySuccess() {
    when(opportunityRepository.findOpportunitySkillCounts())
        .thenReturn(
            List.of(skillCount("Java", 3L), skillCount("React", 1L), skillCount("Spring", 1L)));
    when(opportunityRepository.findOpportunitySkillPairCounts()).thenReturn(List.of());

    List<OpportunityByCategoryDTO> result = adminStatsService.getOpportunitiesByCategory();

    assertEquals(3, result.size());
    assertEquals("Java", result.get(0).category());
    assertEquals(3L, result.get(0).count());
    assertEquals(60.0, result.get(0).percentage());
    assertEquals("React", result.get(1).category());
    assertEquals(20.0, result.get(1).percentage());
    assertEquals("Spring", result.get(2).category());
    assertEquals(20.0, result.get(2).percentage());
  }

  private OpportunitySkillCountProjection skillCount(String skillName, Long opportunityCount) {
    return new OpportunitySkillCountProjection() {
      @Override
      public String getSkillName() {
        return skillName;
      }

      @Override
      public Long getOpportunityCount() {
        return opportunityCount;
      }
    };
  }

  private OpportunitySkillPairProjection skillPair(
      String skillName, String relatedSkillName, Long opportunityCount) {
    return new OpportunitySkillPairProjection() {
      @Override
      public String getSkillName() {
        return skillName;
      }

      @Override
      public String getRelatedSkillName() {
        return relatedSkillName;
      }

      @Override
      public Long getOpportunityCount() {
        return opportunityCount;
      }
    };
  }
}
