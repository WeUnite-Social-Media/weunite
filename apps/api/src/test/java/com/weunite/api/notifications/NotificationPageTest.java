package com.weunite.api.notifications;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

import com.weunite.api.common.exception.NotFoundResourceException;
import com.weunite.api.notifications.domain.Notification;
import com.weunite.api.notifications.domain.NotificationType;
import com.weunite.api.notifications.dto.NotificationDTO;
import com.weunite.api.notifications.dto.NotificationPageDTO;
import com.weunite.api.notifications.repository.NotificationRepository;
import com.weunite.api.notifications.service.NotificationService;
import com.weunite.api.users.domain.Athlete;
import com.weunite.api.users.repository.AthleteRepository;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.transaction.annotation.Transactional;

@SpringBootTest
@Transactional
class NotificationPageTest {

  private static final int TOTAL = 25;

  @Autowired private NotificationService notificationService;
  @Autowired private NotificationRepository notificationRepository;
  @Autowired private AthleteRepository athleteRepository;

  private Long userId;
  private Long otherUserId;

  @BeforeEach
  void seed() {
    userId = athleteRepository.save(new Athlete("Me", "me", "me@example.com", "p")).getId();
    otherUserId =
        athleteRepository.save(new Athlete("Other", "other", "o@example.com", "p")).getId();
    for (int i = 0; i < TOTAL; i++) {
      notificationRepository.save(notification(userId, "mine " + i));
    }
    notificationRepository.save(notification(otherUserId, "someone else's"));
    notificationRepository.flush();
  }

  private static Notification notification(Long owner, String message) {
    Notification notification = new Notification();
    notification.setUserId(owner);
    notification.setType(NotificationType.NEW_FOLLOWER);
    notification.setActorId(99L);
    notification.setActorName("Actor");
    notification.setActorUsername("actor");
    notification.setRelatedEntityId(1L);
    notification.setMessage(message);
    return notification;
  }

  @Test
  @DisplayName("Pages are newest first (created_at, then id), so a tie never reorders")
  void newestFirst() {
    List<Long> all = new ArrayList<>();
    for (int page = 0; page < 3; page++) {
      notificationService.getUserNotificationsPage(userId, page, 10).content().stream()
          .map(NotificationDTO::id)
          .forEach(all::add);
    }

    List<Long> sortedDesc = new ArrayList<>(all);
    sortedDesc.sort(java.util.Comparator.reverseOrder());
    // Ids grow with creation, so id-desc is also the expected newest-first order.
    assertEquals(sortedDesc, all);
  }

  @Test
  @DisplayName("Pages partition the notifications and report totals and hasNext")
  void partition() {
    NotificationPageDTO first = notificationService.getUserNotificationsPage(userId, 0, 10);
    NotificationPageDTO second = notificationService.getUserNotificationsPage(userId, 1, 10);
    NotificationPageDTO third = notificationService.getUserNotificationsPage(userId, 2, 10);

    assertEquals(10, first.content().size());
    assertEquals(10, second.content().size());
    assertEquals(5, third.content().size());
    assertEquals(
        TOTAL,
        new HashSet<>(
                List.of(first, second, third).stream()
                    .flatMap(page -> page.content().stream())
                    .map(NotificationDTO::id)
                    .toList())
            .size());
    assertEquals(0, first.page());
    assertEquals(10, first.size());
    assertEquals(TOTAL, first.totalElements());
    assertEquals(3, first.totalPages());
    assertTrue(first.hasNext());
    assertTrue(second.hasNext());
    assertFalse(third.hasNext());
  }

  @Test
  @DisplayName("Only the owner's notifications are returned")
  void ownerOnly() {
    NotificationPageDTO page = notificationService.getUserNotificationsPage(userId, 0, 50);

    assertEquals(TOTAL, page.content().size());
    assertTrue(page.content().stream().allMatch(item -> item.userId().equals(userId)));
  }

  @Test
  @DisplayName("Size is limited to 50 and at least 1; a negative page becomes 0")
  void clampsPagination() {
    for (int i = 0; i < 40; i++) {
      notificationRepository.save(notification(userId, "extra " + i));
    }

    assertEquals(50, notificationService.getUserNotificationsPage(userId, 0, 500).content().size());
    assertEquals(50, notificationService.getUserNotificationsPage(userId, 0, 500).size());
    assertEquals(1, notificationService.getUserNotificationsPage(userId, 0, 0).content().size());
    assertEquals(0, notificationService.getUserNotificationsPage(userId, -3, 10).page());
  }

  @Test
  @DisplayName("An unknown user is a 404, like the unpaged endpoint")
  void unknownUser() {
    assertThrows(
        NotFoundResourceException.class,
        () -> notificationService.getUserNotificationsPage(123456L, 0, 10));
  }

  @Test
  @DisplayName("The unpaged endpoint keeps returning everything")
  void unpagedUnchanged() {
    assertEquals(TOTAL, notificationService.getUserNotifications(userId).size());
  }
}
