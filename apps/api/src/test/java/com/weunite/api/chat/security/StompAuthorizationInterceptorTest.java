package com.weunite.api.chat.security;

import static org.junit.jupiter.api.Assertions.assertSame;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

import com.weunite.api.chat.repository.ConversationRepository;
import java.util.HashMap;
import java.util.Map;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.messaging.Message;
import org.springframework.messaging.MessageChannel;
import org.springframework.messaging.simp.stomp.StompCommand;
import org.springframework.messaging.simp.stomp.StompHeaderAccessor;
import org.springframework.messaging.support.MessageBuilder;
import org.springframework.security.access.AccessDeniedException;

@ExtendWith(MockitoExtension.class)
class StompAuthorizationInterceptorTest {

  private static final Long USER_ID = 7L;

  @Mock private ConversationRepository conversationRepository;

  @InjectMocks private StompAuthorizationInterceptor interceptor;

  private final MessageChannel channel = mock(MessageChannel.class);

  private Message<?> frame(StompCommand command, String destination, Long sessionUserId) {
    StompHeaderAccessor accessor = StompHeaderAccessor.create(command);
    accessor.setSessionId("session-1");
    accessor.setSubscriptionId("sub-1");
    if (destination != null) {
      accessor.setDestination(destination);
    }
    Map<String, Object> attributes = new HashMap<>();
    if (sessionUserId != null) {
      attributes.put("userId", sessionUserId);
    }
    accessor.setSessionAttributes(attributes);
    accessor.setLeaveMutable(true);
    return MessageBuilder.createMessage(new byte[0], accessor.getMessageHeaders());
  }

  @Test
  @DisplayName("Should let a conversation participant subscribe to the conversation topics")
  void participantCanSubscribeToConversation() {
    when(conversationRepository.isParticipant(11L, USER_ID)).thenReturn(true);

    Message<?> subscribe = frame(StompCommand.SUBSCRIBE, "/topic/conversation/11", USER_ID);
    Message<?> subscribeRead =
        frame(StompCommand.SUBSCRIBE, "/topic/conversation/11/read", USER_ID);

    assertSame(subscribe, interceptor.preSend(subscribe, channel));
    assertSame(subscribeRead, interceptor.preSend(subscribeRead, channel));
  }

  @Test
  @DisplayName("Should reject subscribing to a conversation the user does not belong to")
  void nonParticipantCannotSubscribeToConversation() {
    when(conversationRepository.isParticipant(11L, USER_ID)).thenReturn(false);

    Message<?> subscribe = frame(StompCommand.SUBSCRIBE, "/topic/conversation/11", USER_ID);

    assertThrows(AccessDeniedException.class, () -> interceptor.preSend(subscribe, channel));
  }

  @Test
  @DisplayName("Should only let users subscribe to their own notifications")
  void notificationsAreRestrictedToOwner() {
    Message<?> own = frame(StompCommand.SUBSCRIBE, "/topic/user/7/notifications", USER_ID);
    Message<?> other = frame(StompCommand.SUBSCRIBE, "/topic/user/8/notifications", USER_ID);

    assertSame(own, interceptor.preSend(own, channel));
    assertThrows(AccessDeniedException.class, () -> interceptor.preSend(other, channel));
  }

  @Test
  @DisplayName("Should allow authenticated users to follow presence of other users")
  void presenceIsVisibleToAuthenticatedUsers() {
    Message<?> status = frame(StompCommand.SUBSCRIBE, "/topic/user/8/status", USER_ID);

    assertSame(status, interceptor.preSend(status, channel));
  }

  @Test
  @DisplayName("Should deny unknown or malformed subscription destinations")
  void unknownDestinationsAreDenied() {
    for (String destination :
        new String[] {
          "/topic/conversation/abc",
          "/topic/conversation/11/../12",
          "/topic/conversation/99999999999999999999",
          "/topic/admin/reports",
          "/queue/anything",
          "/topic/user/7/notifications/extra"
        }) {
      Message<?> subscribe = frame(StompCommand.SUBSCRIBE, destination, USER_ID);
      assertThrows(
          AccessDeniedException.class,
          () -> interceptor.preSend(subscribe, channel),
          "destination should be denied: " + destination);
    }
    verifyNoInteractions(conversationRepository);
  }

  @Test
  @DisplayName("Should deny frames from sessions without an authenticated user")
  void unauthenticatedSessionIsDenied() {
    Message<?> subscribe = frame(StompCommand.SUBSCRIBE, "/topic/user/8/status", null);
    Message<?> send = frame(StompCommand.SEND, "/app/chat.sendMessage", null);

    assertThrows(AccessDeniedException.class, () -> interceptor.preSend(subscribe, channel));
    assertThrows(AccessDeniedException.class, () -> interceptor.preSend(send, channel));
  }

  @Test
  @DisplayName("Should allow SEND only to the application destinations")
  void sendIsRestrictedToApplicationDestinations() {
    for (String destination :
        new String[] {"/app/chat.sendMessage", "/app/chat.markAsRead", "/app/user.status"}) {
      Message<?> send = frame(StompCommand.SEND, destination, USER_ID);
      assertSame(send, interceptor.preSend(send, channel));
    }

    Message<?> directToBroker = frame(StompCommand.SEND, "/topic/conversation/11", USER_ID);
    Message<?> forgedNotification =
        frame(StompCommand.SEND, "/topic/user/8/notifications", USER_ID);
    Message<?> unknownApp = frame(StompCommand.SEND, "/app/admin.anything", USER_ID);

    assertThrows(AccessDeniedException.class, () -> interceptor.preSend(directToBroker, channel));
    assertThrows(
        AccessDeniedException.class, () -> interceptor.preSend(forgedNotification, channel));
    assertThrows(AccessDeniedException.class, () -> interceptor.preSend(unknownApp, channel));
  }

  @Test
  @DisplayName("Should not interfere with frames other than SUBSCRIBE and SEND")
  void otherFramesPassThrough() {
    Message<?> unsubscribe = frame(StompCommand.UNSUBSCRIBE, null, USER_ID);
    Message<?> disconnect = frame(StompCommand.DISCONNECT, null, USER_ID);

    assertSame(unsubscribe, interceptor.preSend(unsubscribe, channel));
    assertSame(disconnect, interceptor.preSend(disconnect, channel));
  }
}
