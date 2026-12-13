package com.weunite.api.chat.controller;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

import com.weunite.api.chat.domain.Message;
import com.weunite.api.chat.dto.MarkMessagesAsReadRequestDTO;
import com.weunite.api.chat.dto.SendMessageRequestDTO;
import com.weunite.api.chat.repository.ConversationRepository;
import com.weunite.api.chat.service.MessageService;
import com.weunite.api.common.exception.ForbiddenException;
import com.weunite.api.common.exception.UnauthorizedException;
import com.weunite.api.common.security.service.AuthenticatedUserService;
import com.weunite.api.common.storage.service.CloudinaryService;
import java.util.HashMap;
import java.util.Map;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.messaging.simp.SimpMessageHeaderAccessor;
import org.springframework.messaging.simp.SimpMessagingTemplate;
import org.springframework.mock.web.MockMultipartFile;
import org.springframework.security.oauth2.jwt.Jwt;

@ExtendWith(MockitoExtension.class)
class ChatControllerTest {

  @Mock private MessageService messageService;
  @Mock private SimpMessagingTemplate messagingTemplate;
  @Mock private AuthenticatedUserService authenticatedUserService;
  @Mock private CloudinaryService cloudinaryService;
  @Mock private ConversationRepository conversationRepository;

  @InjectMocks private ChatController chatController;

  @Test
  @DisplayName("Should upload chat attachments through Cloudinary")
  void uploadFileUsesCloudinaryService() {
    Jwt jwt = mock(Jwt.class);
    MockMultipartFile file =
        new MockMultipartFile("file", "photo.png", "image/png", "image-content".getBytes());

    when(authenticatedUserService.requireMatchingUserId(jwt, 5L)).thenReturn(5L);
    when(conversationRepository.isParticipant(11L, 5L)).thenReturn(true);
    when(cloudinaryService.uploadChatAttachment(file, 11L, 5L))
        .thenReturn("https://cdn.example/chat/photo.png");

    ResponseEntity<?> response = chatController.uploadFile(jwt, file, 11L, 5L);

    assertEquals(HttpStatus.OK, response.getStatusCode());
    assertEquals(
        Map.of("fileUrl", "https://cdn.example/chat/photo.png", "fileType", "IMAGE"),
        response.getBody());
    verify(cloudinaryService).uploadChatAttachment(file, 11L, 5L);
  }

  @Test
  @DisplayName("Should reject empty chat uploads before calling Cloudinary")
  void uploadFileRejectsEmptyFile() {
    Jwt jwt = mock(Jwt.class);
    MockMultipartFile file = new MockMultipartFile("file", "empty.txt", "text/plain", new byte[0]);

    when(authenticatedUserService.requireMatchingUserId(jwt, 5L)).thenReturn(5L);
    when(conversationRepository.isParticipant(11L, 5L)).thenReturn(true);

    ResponseEntity<?> response = chatController.uploadFile(jwt, file, 11L, 5L);

    assertEquals(HttpStatus.BAD_REQUEST, response.getStatusCode());
    assertEquals(Map.of("error", "Arquivo vazio"), response.getBody());
    verifyNoInteractions(cloudinaryService);
  }

  @Test
  @DisplayName("Should reject active content such as SVG or HTML as chat attachment")
  void uploadFileRejectsDisallowedTypes() {
    Jwt jwt = mock(Jwt.class);
    when(authenticatedUserService.requireMatchingUserId(jwt, 5L)).thenReturn(5L);
    when(conversationRepository.isParticipant(11L, 5L)).thenReturn(true);

    MockMultipartFile svg =
        new MockMultipartFile("file", "x.svg", "image/svg+xml", "<svg onload=a()/>".getBytes());
    MockMultipartFile html =
        new MockMultipartFile("file", "x.html", "text/html", "<script>a()</script>".getBytes());
    MockMultipartFile disguised =
        new MockMultipartFile("file", "x.html", "image/png", "<script>a()</script>".getBytes());

    for (MockMultipartFile file : new MockMultipartFile[] {svg, html, disguised}) {
      ResponseEntity<?> response = chatController.uploadFile(jwt, file, 11L, 5L);
      assertEquals(HttpStatus.BAD_REQUEST, response.getStatusCode());
      assertEquals(Map.of("error", "Tipo de arquivo nao permitido"), response.getBody());
    }
    verifyNoInteractions(cloudinaryService);
  }

  @Test
  @DisplayName("Should reject chat uploads to conversations the sender is not part of")
  void uploadFileRejectsNonParticipants() {
    Jwt jwt = mock(Jwt.class);
    MockMultipartFile file =
        new MockMultipartFile("file", "photo.png", "image/png", "image-content".getBytes());

    when(authenticatedUserService.requireMatchingUserId(jwt, 5L)).thenReturn(5L);
    when(conversationRepository.isParticipant(11L, 5L)).thenReturn(false);

    ResponseEntity<?> response = chatController.uploadFile(jwt, file, 11L, 5L);

    assertEquals(HttpStatus.BAD_REQUEST, response.getStatusCode());
    assertEquals(Map.of("error", "Voce nao participa desta conversa"), response.getBody());
    verifyNoInteractions(cloudinaryService);
  }

  private SimpMessageHeaderAccessor sessionOf(Long userId) {
    SimpMessageHeaderAccessor accessor = SimpMessageHeaderAccessor.create();
    Map<String, Object> attributes = new HashMap<>();
    if (userId != null) {
      attributes.put("userId", userId);
    }
    accessor.setSessionAttributes(attributes);
    return accessor;
  }

  @Test
  @DisplayName("Should reject a websocket message whose senderId is not the authenticated user")
  void sendMessageRejectsSpoofedSender() {
    SendMessageRequestDTO spoofed =
        new SendMessageRequestDTO(11L, 99L, "hi", Message.MessageType.TEXT);

    assertThrows(
        ForbiddenException.class, () -> chatController.sendMessage(spoofed, sessionOf(5L)));

    verifyNoInteractions(messageService);
    verifyNoInteractions(messagingTemplate);
  }

  @Test
  @DisplayName("Should reject a websocket message from a session without authenticated user")
  void sendMessageRejectsAnonymousSession() {
    SendMessageRequestDTO request =
        new SendMessageRequestDTO(11L, 5L, "hi", Message.MessageType.TEXT);

    assertThrows(
        UnauthorizedException.class, () -> chatController.sendMessage(request, sessionOf(null)));

    verifyNoInteractions(messageService);
  }

  @Test
  @DisplayName("Should publish the message when sender matches the authenticated session user")
  void sendMessagePublishesForAuthenticatedSender() {
    SendMessageRequestDTO request =
        new SendMessageRequestDTO(11L, 5L, "hi", Message.MessageType.TEXT);

    chatController.sendMessage(request, sessionOf(5L));

    verify(messageService).sendMessage(request);
    verify(messagingTemplate).convertAndSend(eq("/topic/conversation/11"), (Object) any());
  }

  @Test
  @DisplayName("Should reject markAsRead on behalf of another user")
  void markAsReadRejectsOtherUser() {
    MarkMessagesAsReadRequestDTO request = new MarkMessagesAsReadRequestDTO(11L, 99L);

    assertThrows(
        ForbiddenException.class, () -> chatController.markAsRead(request, sessionOf(5L)));

    verify(messageService, never()).markMessagesAsRead(any(), any());
  }
}
