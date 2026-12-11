package com.weunite.api.chat.security;

import com.weunite.api.chat.repository.ConversationRepository;
import java.util.Set;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import lombok.RequiredArgsConstructor;
import org.springframework.messaging.Message;
import org.springframework.messaging.MessageChannel;
import org.springframework.messaging.simp.stomp.StompCommand;
import org.springframework.messaging.simp.stomp.StompHeaderAccessor;
import org.springframework.messaging.support.ChannelInterceptor;
import org.springframework.messaging.support.MessageHeaderAccessor;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.stereotype.Component;

/**
 * Authorizes STOMP SUBSCRIBE and SEND frames. CONNECT is authenticated separately (JWT), this
 * interceptor decides what an authenticated session may read and publish:
 *
 * <ul>
 *   <li>conversation topics only for participants of that conversation;
 *   <li>notification topics only for the owner of the notifications;
 *   <li>presence topics for any authenticated user (the apps show other users' online status);
 *   <li>clients may only SEND to the application destinations, never directly to a broker topic.
 * </ul>
 *
 * Everything not listed here is denied.
 */
@Component
@RequiredArgsConstructor
public class StompAuthorizationInterceptor implements ChannelInterceptor {

  private static final Set<String> ALLOWED_SEND_DESTINATIONS =
      Set.of("/app/chat.sendMessage", "/app/chat.markAsRead", "/app/user.status");

  private static final Pattern CONVERSATION_TOPIC =
      Pattern.compile("^/topic/conversation/(\\d{1,18})(?:/read)?$");
  private static final Pattern USER_NOTIFICATIONS_TOPIC =
      Pattern.compile("^/topic/user/(\\d{1,18})/notifications$");
  private static final Pattern USER_STATUS_TOPIC =
      Pattern.compile("^/topic/user/\\d{1,18}/status$");

  private final ConversationRepository conversationRepository;

  @Override
  public Message<?> preSend(Message<?> message, MessageChannel channel) {
    StompHeaderAccessor accessor =
        MessageHeaderAccessor.getAccessor(message, StompHeaderAccessor.class);

    if (accessor == null) {
      // Never fail open: rebuild the accessor from the headers instead of skipping the check.
      accessor = StompHeaderAccessor.wrap(message);
    }

    if (accessor.getCommand() == null) {
      return message;
    }

    StompCommand command = accessor.getCommand();

    if (StompCommand.SUBSCRIBE.equals(command)) {
      authorizeSubscribe(accessor);
    } else if (StompCommand.SEND.equals(command)) {
      authorizeSend(accessor);
    }

    return message;
  }

  private void authorizeSubscribe(StompHeaderAccessor accessor) {
    Long userId = requireUserId(accessor);
    String destination = accessor.getDestination();

    if (destination == null) {
      throw denied("Destino de inscricao ausente");
    }

    Matcher conversation = CONVERSATION_TOPIC.matcher(destination);
    if (conversation.matches()) {
      Long conversationId = Long.valueOf(conversation.group(1));
      if (!conversationRepository.isParticipant(conversationId, userId)) {
        throw denied("Voce nao participa desta conversa");
      }
      return;
    }

    Matcher notifications = USER_NOTIFICATIONS_TOPIC.matcher(destination);
    if (notifications.matches()) {
      if (!Long.valueOf(notifications.group(1)).equals(userId)) {
        throw denied("Notificacoes pertencem a outro usuario");
      }
      return;
    }

    if (USER_STATUS_TOPIC.matcher(destination).matches()) {
      return;
    }

    throw denied("Destino de inscricao nao permitido");
  }

  private void authorizeSend(StompHeaderAccessor accessor) {
    requireUserId(accessor);

    String destination = accessor.getDestination();
    if (destination == null || !ALLOWED_SEND_DESTINATIONS.contains(destination)) {
      throw denied("Destino de envio nao permitido");
    }
  }

  private Long requireUserId(StompHeaderAccessor accessor) {
    Long userId = StompSessionUser.findUserId(accessor);
    if (userId == null) {
      throw denied("Sessao websocket nao autenticada");
    }
    return userId;
  }

  private AccessDeniedException denied(String reason) {
    return new AccessDeniedException(reason);
  }
}
