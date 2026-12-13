package com.weunite.api.chat.controller;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;

import com.weunite.api.chat.domain.Conversation;
import com.weunite.api.chat.repository.ConversationRepository;
import com.weunite.api.common.security.service.JwtService;
import com.weunite.api.users.domain.User;
import com.weunite.api.users.repository.UserRepository;
import java.lang.reflect.Type;
import java.util.List;
import java.util.concurrent.ArrayBlockingQueue;
import java.util.concurrent.BlockingQueue;
import java.util.concurrent.TimeUnit;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.messaging.converter.StringMessageConverter;
import org.springframework.messaging.simp.SimpMessagingTemplate;
import org.springframework.messaging.simp.stomp.StompFrameHandler;
import org.springframework.messaging.simp.stomp.StompHeaders;
import org.springframework.messaging.simp.stomp.StompSession;
import org.springframework.messaging.simp.stomp.StompSessionHandlerAdapter;
import org.springframework.scheduling.concurrent.ThreadPoolTaskScheduler;
import org.springframework.web.socket.WebSocketHttpHeaders;
import org.springframework.web.socket.client.standard.StandardWebSocketClient;
import org.springframework.web.socket.messaging.WebSocketStompClient;
import org.springframework.web.socket.sockjs.client.SockJsClient;
import org.springframework.web.socket.sockjs.client.WebSocketTransport;

/** Drives the real STOMP endpoint so the CONNECT/SUBSCRIBE interceptor is exercised end to end. */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
class ChatSubscriptionSecurityIntegrationTest {

  @LocalServerPort private int port;

  @Autowired private UserRepository userRepository;

  @Autowired private ConversationRepository conversationRepository;

  @Autowired private JwtService jwtService;

  @Autowired private SimpMessagingTemplate messagingTemplate;

  @Test
  @DisplayName("Only participants receive a conversation's messages over websocket")
  void onlyParticipantsReceiveConversationMessages() throws Exception {
    User first = userRepository.save(new User("First", "wsfirst", "wsfirst@example.com", "p"));
    User second = userRepository.save(new User("Second", "wssecond", "wssecond@example.com", "p"));
    User outsider =
        userRepository.save(new User("Outsider", "wsoutsider", "wsoutsider@example.com", "p"));

    Conversation conversation = new Conversation();
    conversation.getParticipants().add(first);
    conversation.getParticipants().add(second);
    Long conversationId = conversationRepository.saveAndFlush(conversation).getId();
    String topic = "/topic/conversation/" + conversationId;

    Received participant = subscribe(jwtService.generateToken(first), topic);
    Received intruder = subscribe(jwtService.generateToken(outsider), topic);

    // Give the broker time to register (or refuse) both subscriptions.
    Thread.sleep(500);
    messagingTemplate.convertAndSend(topic, "segredo");

    assertEquals("segredo", participant.messages.poll(5, TimeUnit.SECONDS));
    assertNull(intruder.messages.poll(1, TimeUnit.SECONDS));
    assertEquals("ERROR", intruder.errors.poll(5, TimeUnit.SECONDS));
  }

  @Test
  @DisplayName("A refused SUBSCRIBE answers ERROR with the receipt-id the client sent")
  void refusedSubscriptionErrorCarriesTheReceiptId() throws Exception {
    User first = userRepository.save(new User("First", "wsrfirst", "wsrfirst@example.com", "p"));
    User outsider =
        userRepository.save(new User("Outsider", "wsroutsider", "wsroutsider@example.com", "p"));

    Conversation conversation = new Conversation();
    conversation.getParticipants().add(first);
    Long conversationId = conversationRepository.saveAndFlush(conversation).getId();

    // Clients can't tell which of their subscriptions an ERROR is about unless it echoes the
    // receipt of the refused SUBSCRIBE, so they can drop that one and keep the others.
    Received intruder =
        subscribe(
            jwtService.generateToken(outsider),
            "/topic/conversation/" + conversationId,
            "sub-conversation-" + conversationId);

    StompHeaders error = intruder.errorHeaders.poll(5, TimeUnit.SECONDS);
    assertNotNull(error);
    assertEquals("sub-conversation-" + conversationId, error.getFirst("receipt-id"));
    assertEquals("Inscricao nao permitida neste topico", error.getFirst("message"));
  }

  private Received subscribe(String token, String topic) throws Exception {
    return subscribe(token, topic, null);
  }

  private Received subscribe(String token, String topic, String receipt) throws Exception {
    WebSocketStompClient client =
        new WebSocketStompClient(
            new SockJsClient(List.of(new WebSocketTransport(new StandardWebSocketClient()))));
    client.setMessageConverter(new StringMessageConverter());
    // The client only sends a SUBSCRIBE receipt header when it can time the receipt out.
    ThreadPoolTaskScheduler scheduler = new ThreadPoolTaskScheduler();
    scheduler.initialize();
    client.setTaskScheduler(scheduler);

    Received received = new Received();
    StompHeaders connectHeaders = new StompHeaders();
    connectHeaders.add("Authorization", "Bearer " + token);

    StompSession session =
        client
            .connectAsync(
                "http://localhost:" + port + "/ws",
                new WebSocketHttpHeaders(),
                connectHeaders,
                new StompSessionHandlerAdapter() {
                  @Override
                  public void handleFrame(StompHeaders headers, Object payload) {
                    received.errors.offer("ERROR");
                    received.errorHeaders.offer(headers);
                  }

                  @Override
                  public void handleTransportError(StompSession session, Throwable exception) {
                    received.errors.offer("ERROR");
                  }
                })
            .get(5, TimeUnit.SECONDS);

    StompHeaders subscribeHeaders = new StompHeaders();
    subscribeHeaders.setDestination(topic);
    if (receipt != null) {
      subscribeHeaders.setReceipt(receipt);
    }
    session.subscribe(
        subscribeHeaders,
        new StompFrameHandler() {
          @Override
          public Type getPayloadType(StompHeaders headers) {
            return String.class;
          }

          @Override
          public void handleFrame(StompHeaders headers, Object payload) {
            received.messages.offer((String) payload);
          }
        });

    return received;
  }

  private static final class Received {
    private final BlockingQueue<String> messages = new ArrayBlockingQueue<>(10);
    private final BlockingQueue<String> errors = new ArrayBlockingQueue<>(10);
    private final BlockingQueue<StompHeaders> errorHeaders = new ArrayBlockingQueue<>(10);
  }
}
