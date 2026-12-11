package com.weunite.api.chat.security;

import org.springframework.messaging.simp.SimpMessageHeaderAccessor;

/**
 * Resolves the authenticated user of a STOMP session. The id is stored in the session attributes
 * when the CONNECT frame is validated against the JWT, so it can never be influenced by the
 * payload of later frames.
 */
public final class StompSessionUser {

  public static final String USER_ID_ATTRIBUTE = "userId";

  private StompSessionUser() {}

  /** Returns the authenticated user id of the session, or {@code null} when there is none. */
  public static Long findUserId(SimpMessageHeaderAccessor accessor) {
    if (accessor == null || accessor.getSessionAttributes() == null) {
      return null;
    }

    Object userId = accessor.getSessionAttributes().get(USER_ID_ATTRIBUTE);

    if (userId instanceof Number number) {
      return number.longValue();
    }

    if (userId instanceof String value && !value.isBlank()) {
      try {
        return Long.parseLong(value.trim());
      } catch (NumberFormatException exception) {
        return null;
      }
    }

    return null;
  }
}
