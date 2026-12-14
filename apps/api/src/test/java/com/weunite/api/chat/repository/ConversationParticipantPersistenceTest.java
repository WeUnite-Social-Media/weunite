package com.weunite.api.chat.repository;

import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

import com.weunite.api.chat.domain.Conversation;
import com.weunite.api.users.domain.User;
import com.weunite.api.users.repository.UserRepository;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.orm.jpa.DataJpaTest;

@DataJpaTest
class ConversationParticipantPersistenceTest {

  @Autowired private ConversationRepository conversationRepository;

  @Autowired private UserRepository userRepository;

  @Test
  @DisplayName("Should tell whether a user takes part in a conversation")
  void existsByIdAndParticipantsId() {
    User first = userRepository.save(new User("First", "first", "first@example.com", "p"));
    User second = userRepository.save(new User("Second", "second", "second@example.com", "p"));
    User outsider =
        userRepository.save(new User("Outsider", "outsider", "outsider@example.com", "p"));

    Conversation conversation = new Conversation();
    conversation.getParticipants().add(first);
    conversation.getParticipants().add(second);
    Conversation saved = conversationRepository.saveAndFlush(conversation);

    assertTrue(conversationRepository.existsByIdAndParticipantsId(saved.getId(), first.getId()));
    assertTrue(conversationRepository.existsByIdAndParticipantsId(saved.getId(), second.getId()));
    assertFalse(
        conversationRepository.existsByIdAndParticipantsId(saved.getId(), outsider.getId()));
    assertFalse(
        conversationRepository.existsByIdAndParticipantsId(saved.getId() + 1, first.getId()));
  }
}
