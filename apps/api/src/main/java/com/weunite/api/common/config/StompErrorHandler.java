package com.weunite.api.common.config;

import org.springframework.messaging.Message;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.web.socket.messaging.StompSubProtocolErrorHandler;

/**
 * Builds the STOMP ERROR frame sent when a client frame is rejected (the server still closes the
 * session afterwards, as STOMP requires).
 *
 * <p>Registering any {@link StompSubProtocolErrorHandler} makes the ERROR carry the {@code
 * receipt-id} of the rejected frame when the client sent a {@code receipt} header, which Spring
 * leaves out without one. Clients put a receipt on each SUBSCRIBE, so a subscription refused by
 * {@code ChatSubscriptionAuthorizer} can be told apart from the others and dropped instead of being
 * retried on every reconnect. A refusal also reports the authorizer's own message rather than the
 * channel's wrapper exception.
 */
public class StompErrorHandler extends StompSubProtocolErrorHandler {

  @Override
  public Message<byte[]> handleClientMessageProcessingError(
      Message<byte[]> clientMessage, Throwable ex) {
    return super.handleClientMessageProcessingError(clientMessage, accessDeniedCause(ex));
  }

  private static Throwable accessDeniedCause(Throwable ex) {
    for (Throwable cause = ex; cause != null; cause = cause.getCause()) {
      if (cause instanceof AccessDeniedException) {
        return cause;
      }
    }
    return ex;
  }
}
