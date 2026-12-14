package com.weunite.api.chat.service;

import com.weunite.api.chat.repository.ConversationRepository;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.stereotype.Service;

/**
 * Decides which STOMP topics a websocket session may subscribe to. CONNECT only proves who the user
 * is; without this check any signed-in user could follow another user's conversation or
 * notifications just by subscribing to its topic.
 */
@Service
public class ChatSubscriptionAuthorizer {

  private static final Pattern CONVERSATION_TOPIC =
      Pattern.compile("^/topic/conversation/([0-9]+)(/read)?$");
  private static final Pattern USER_NOTIFICATIONS_TOPIC =
      Pattern.compile("^/topic/user/([0-9]+)/notifications$");
  private static final Pattern USER_STATUS_TOPIC = Pattern.compile("^/topic/user/[0-9]+/status$");

  private final ConversationRepository conversationRepository;

  public ChatSubscriptionAuthorizer(ConversationRepository conversationRepository) {
    this.conversationRepository = conversationRepository;
  }

  public void authorize(String destination, Long userId) {
    if (destination == null || userId == null) {
      throw denied();
    }

    Matcher conversation = CONVERSATION_TOPIC.matcher(destination);
    if (conversation.matches()) {
      Long conversationId = Long.valueOf(conversation.group(1));
      if (!conversationRepository.existsByIdAndParticipantsId(conversationId, userId)) {
        throw denied();
      }
      return;
    }

    Matcher notifications = USER_NOTIFICATIONS_TOPIC.matcher(destination);
    if (notifications.matches()) {
      if (!userId.equals(Long.valueOf(notifications.group(1)))) {
        throw denied();
      }
      return;
    }

    // Online status is shown to anyone who opens a chat or profile.
    if (USER_STATUS_TOPIC.matcher(destination).matches()) {
      return;
    }

    throw denied();
  }

  private static AccessDeniedException denied() {
    return new AccessDeniedException("Inscricao nao permitida neste topico");
  }
}
