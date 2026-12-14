package com.weunite.api.performance;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

import com.weunite.api.chat.domain.Conversation;
import com.weunite.api.chat.domain.Message;
import com.weunite.api.chat.dto.ConversationDTO;
import com.weunite.api.chat.mapper.ConversationMapper;
import com.weunite.api.chat.repository.ConversationRepository;
import com.weunite.api.chat.repository.MessageRepository;
import com.weunite.api.chat.service.ConversationService;
import com.weunite.api.support.QueryCounter;
import com.weunite.api.users.domain.Athlete;
import com.weunite.api.users.repository.AthleteRepository;
import jakarta.persistence.EntityManager;
import java.util.HashSet;
import java.util.List;
import java.util.Set;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.transaction.annotation.Transactional;

@SpringBootTest(
    properties = {
      "spring.jpa.properties.hibernate.generate_statistics=true",
      "spring.jpa.properties.hibernate.default_batch_fetch_size=50"
    })
@Transactional
class ConversationListingQueryCountTest {

  private static final int CONVERSATIONS = 10;
  private static final int MESSAGES = 3;

  @Autowired private ConversationService conversationService;
  @Autowired private ConversationMapper conversationMapper;
  @Autowired private ConversationRepository conversationRepository;
  @Autowired private MessageRepository messageRepository;
  @Autowired private AthleteRepository athleteRepository;
  @Autowired private EntityManager entityManager;

  private Athlete viewer;

  private void seed() throws InterruptedException {
    viewer = athleteRepository.save(new Athlete("Viewer", "viewer", "viewer@example.com", "p"));
    for (int i = 0; i < CONVERSATIONS; i++) {
      Athlete peer =
          athleteRepository.save(new Athlete("Peer" + i, "peer" + i, "peer" + i + "@e.com", "p"));
      Conversation conversation = new Conversation();
      conversation.setParticipants(new HashSet<>(Set.of(viewer, peer)));
      conversation = conversationRepository.save(conversation);
      for (int m = 0; m < MESSAGES; m++) {
        Message message = new Message();
        message.setConversation(conversation);
        // The viewer sent the first message of every conversation; the others are unread by them
        // (except the second one in even conversations).
        message.setSender(m == 0 ? viewer : peer);
        message.setContent("message " + m);
        message.setRead(m == 0 || (i % 2 == 0 && m == 1));
        messageRepository.saveAndFlush(message);
        Thread.sleep(3); // distinct createdAt, so the "last message" is well defined
      }
    }
  }

  @Test
  @DisplayName("GET /conversations/user/{id} should not query messages per conversation")
  void listsConversationsWithoutNPlusOne() throws InterruptedException {
    seed();
    Long viewerId = viewer.getId();

    var measured =
        QueryCounter.measure(
            entityManager, () -> conversationService.getUserConversations(viewerId));

    List<ConversationDTO> result = measured.result();
    assertEquals(CONVERSATIONS, result.size());
    assertTrue(measured.queries() <= 6, "queries: " + measured.queries());
  }

  @Test
  @DisplayName("The batched listing returns the same last message and unread count as per-item")
  void sameContentAsPerConversationMapping() throws InterruptedException {
    seed();
    Long viewerId = viewer.getId();
    entityManager.flush();
    entityManager.clear();

    List<ConversationDTO> expected =
        conversationRepository.findAllByUserId(viewerId).stream()
            .map(conversation -> conversationMapper.toDTO(conversation, viewerId))
            .toList();
    entityManager.clear();
    List<ConversationDTO> actual = conversationService.getUserConversations(viewerId);

    assertEquals(expected, actual);
    assertTrue(actual.stream().anyMatch(c -> c.unreadCount() == 2));
    assertTrue(actual.stream().anyMatch(c -> c.unreadCount() == 1));
  }
}
