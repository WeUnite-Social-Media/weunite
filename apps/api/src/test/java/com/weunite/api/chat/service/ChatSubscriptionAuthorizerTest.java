package com.weunite.api.chat.service;

import static org.junit.jupiter.api.Assertions.assertDoesNotThrow;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

import com.weunite.api.chat.repository.ConversationRepository;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.security.access.AccessDeniedException;

@ExtendWith(MockitoExtension.class)
class ChatSubscriptionAuthorizerTest {

  @Mock private ConversationRepository conversationRepository;

  @InjectMocks private ChatSubscriptionAuthorizer authorizer;

  @Test
  @DisplayName("Participants can follow a conversation and its read receipts")
  void participantSubscribesToConversation() {
    when(conversationRepository.existsByIdAndParticipantsId(11L, 5L)).thenReturn(true);

    assertDoesNotThrow(() -> authorizer.authorize("/topic/conversation/11", 5L));
    assertDoesNotThrow(() -> authorizer.authorize("/topic/conversation/11/read", 5L));
  }

  @Test
  @DisplayName("Someone outside the conversation cannot read its messages")
  void outsiderCannotSubscribeToConversation() {
    when(conversationRepository.existsByIdAndParticipantsId(11L, 9L)).thenReturn(false);

    assertThrows(
        AccessDeniedException.class, () -> authorizer.authorize("/topic/conversation/11", 9L));
    assertThrows(
        AccessDeniedException.class, () -> authorizer.authorize("/topic/conversation/11/read", 9L));
  }

  @Test
  @DisplayName("Notifications are only delivered to their owner")
  void notificationsBelongToTheirOwner() {
    assertDoesNotThrow(() -> authorizer.authorize("/topic/user/5/notifications", 5L));
    assertThrows(
        AccessDeniedException.class, () -> authorizer.authorize("/topic/user/6/notifications", 5L));
  }

  @Test
  @DisplayName("Online status stays visible to other users")
  void presenceIsPublicToSignedInUsers() {
    assertDoesNotThrow(() -> authorizer.authorize("/topic/user/6/status", 5L));
  }

  @Test
  @DisplayName("Unknown destinations and anonymous sessions are refused")
  void refusesUnknownDestinationsAndAnonymousSessions() {
    assertThrows(AccessDeniedException.class, () -> authorizer.authorize("/topic/admin", 5L));
    assertThrows(
        AccessDeniedException.class, () -> authorizer.authorize("/topic/conversation/abc", 5L));
    assertThrows(AccessDeniedException.class, () -> authorizer.authorize(null, 5L));
    assertThrows(
        AccessDeniedException.class, () -> authorizer.authorize("/topic/user/5/status", null));
    verifyNoInteractions(conversationRepository);
  }
}
