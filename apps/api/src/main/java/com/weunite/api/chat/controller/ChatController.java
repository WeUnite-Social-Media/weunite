package com.weunite.api.chat.controller;

import com.weunite.api.chat.dto.MarkMessagesAsReadRequestDTO;
import com.weunite.api.chat.dto.MessageDTO;
import com.weunite.api.chat.dto.SendMessageRequestDTO;
import com.weunite.api.chat.repository.ConversationRepository;
import com.weunite.api.chat.security.StompSessionUser;
import com.weunite.api.chat.service.MessageService;
import com.weunite.api.common.exception.ForbiddenException;
import com.weunite.api.common.exception.UnauthorizedException;
import com.weunite.api.common.security.service.AuthenticatedUserService;
import com.weunite.api.common.storage.service.CloudinaryService;
import jakarta.validation.Valid;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import lombok.RequiredArgsConstructor;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.ResponseEntity;
import org.springframework.messaging.handler.annotation.MessageMapping;
import org.springframework.messaging.handler.annotation.Payload;
import org.springframework.messaging.simp.SimpMessageHeaderAccessor;
import org.springframework.messaging.simp.SimpMessagingTemplate;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Controller;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseBody;
import org.springframework.web.multipart.MultipartFile;

@Controller
@RequiredArgsConstructor
@RequestMapping("/api")
public class ChatController {

  private static final Logger logger = LoggerFactory.getLogger(ChatController.class);

  // SVG and other active content are deliberately not allowed: they can carry scripts.
  private static final Set<String> ALLOWED_ATTACHMENT_EXTENSIONS =
      Set.of(
          "jpg", "jpeg", "png", "gif", "webp", "heic", "heif", "avif", "bmp", "pdf", "doc", "docx",
          "xls", "xlsx", "ppt", "pptx", "txt");

  private static final Set<String> ALLOWED_DOCUMENT_CONTENT_TYPES =
      Set.of(
          "application/pdf",
          "text/plain",
          "application/msword",
          "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
          "application/vnd.ms-excel",
          "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
          "application/vnd.ms-powerpoint",
          "application/vnd.openxmlformats-officedocument.presentationml.presentation");

  private final MessageService messageService;
  private final SimpMessagingTemplate messagingTemplate;
  private final AuthenticatedUserService authenticatedUserService;
  private final CloudinaryService cloudinaryService;
  private final ConversationRepository conversationRepository;

  @MessageMapping("/chat.sendMessage")
  public void sendMessage(
      @Payload @Valid SendMessageRequestDTO request, SimpMessageHeaderAccessor headerAccessor) {
    Long authenticatedUserId = requireSessionUserId(headerAccessor);
    requireSameUser(authenticatedUserId, request.senderId());

    MessageDTO messageDTO = messageService.sendMessage(request);

    messagingTemplate.convertAndSend("/topic/conversation/" + request.conversationId(), messageDTO);
  }

  @MessageMapping("/chat.markAsRead")
  public void markAsRead(
      @Payload @Valid MarkMessagesAsReadRequestDTO request,
      SimpMessageHeaderAccessor headerAccessor) {
    Long authenticatedUserId = requireSessionUserId(headerAccessor);
    requireSameUser(authenticatedUserId, request.userId());

    messageService.markMessagesAsRead(request.conversationId(), request.userId());

    messagingTemplate.convertAndSend(
        "/topic/conversation/" + request.conversationId() + "/read", request.userId());
  }

  private static boolean isAllowedAttachment(MultipartFile file) {
    String contentType = file.getContentType();
    String filename = file.getOriginalFilename();

    if (contentType == null || filename == null) {
      return false;
    }

    int extensionStart = filename.lastIndexOf('.');
    if (extensionStart < 0) {
      return false;
    }

    String extension = filename.substring(extensionStart + 1).toLowerCase(Locale.ROOT);
    if (!ALLOWED_ATTACHMENT_EXTENSIONS.contains(extension)) {
      return false;
    }

    String normalizedContentType = contentType.toLowerCase(Locale.ROOT).split(";")[0].trim();
    boolean isImage =
        normalizedContentType.startsWith("image/") && !normalizedContentType.contains("svg");

    return isImage || ALLOWED_DOCUMENT_CONTENT_TYPES.contains(normalizedContentType);
  }

  private Long requireSessionUserId(SimpMessageHeaderAccessor headerAccessor) {
    Long userId = StompSessionUser.findUserId(headerAccessor);
    if (userId == null) {
      throw new UnauthorizedException("Usuario autenticado nao encontrado na sessao websocket");
    }
    return userId;
  }

  private void requireSameUser(Long authenticatedUserId, Long requestedUserId) {
    if (!authenticatedUserId.equals(requestedUserId)) {
      throw new ForbiddenException("Acao nao permitida para outro usuario");
    }
  }

  @DeleteMapping("/messages/{messageId}")
  @ResponseBody
  public ResponseEntity<Map<String, Object>> deleteMessage(
      @AuthenticationPrincipal Jwt jwt, @PathVariable Long messageId) {
    Long authenticatedUserId = authenticatedUserService.requireUserId(jwt);
    MessageDTO deletedMessage = messageService.deleteMessage(messageId, authenticatedUserId);

    Map<String, Object> deleteEvent =
        Map.of(
            "type",
            "DELETE",
            "messageId",
            messageId,
            "forEveryone",
            true,
            "userId",
            authenticatedUserId);

    messagingTemplate.convertAndSend(
        "/topic/conversation/" + deletedMessage.conversationId(), deleteEvent);

    return ResponseEntity.ok(Map.of("success", true));
  }

  @PutMapping("/messages/{messageId}")
  @ResponseBody
  public ResponseEntity<MessageDTO> editMessage(
      @AuthenticationPrincipal Jwt jwt,
      @PathVariable Long messageId,
      @RequestParam Long userId,
      @RequestParam String content) {
    Long authenticatedUserId = authenticatedUserService.requireMatchingUserId(jwt, userId);
    MessageDTO editedMessage = messageService.editMessage(messageId, authenticatedUserId, content);

    messagingTemplate.convertAndSend(
        "/topic/conversation/" + editedMessage.conversationId(), editedMessage);

    return ResponseEntity.ok(editedMessage);
  }

  @PostMapping("/messages/upload")
  @ResponseBody
  public ResponseEntity<?> uploadFile(
      @AuthenticationPrincipal Jwt jwt,
      @RequestParam("file") MultipartFile file,
      @RequestParam("conversationId") Long conversationId,
      @RequestParam("senderId") Long senderId) {
    try {
      authenticatedUserService.requireMatchingUserId(jwt, senderId);

      if (!conversationRepository.isParticipant(conversationId, senderId)) {
        throw new ForbiddenException("Voce nao participa desta conversa");
      }

      if (file.isEmpty()) {
        return ResponseEntity.badRequest().body(Map.of("error", "Arquivo vazio"));
      }

      if (file.getSize() > 10 * 1024 * 1024) {
        return ResponseEntity.badRequest()
            .body(Map.of("error", "Arquivo muito grande. Maximo 10MB"));
      }

      if (!isAllowedAttachment(file)) {
        return ResponseEntity.badRequest().body(Map.of("error", "Tipo de arquivo nao permitido"));
      }

      String fileUrl = cloudinaryService.uploadChatAttachment(file, conversationId, senderId);
      String contentType = file.getContentType();
      String fileType = contentType != null && contentType.startsWith("image/") ? "IMAGE" : "FILE";

      return ResponseEntity.ok(Map.of("fileUrl", fileUrl, "fileType", fileType));
    } catch (ForbiddenException | UnauthorizedException e) {
      return ResponseEntity.badRequest().body(Map.of("error", e.getMessage()));
    } catch (Exception e) {
      logger.warn("Falha ao enviar anexo do chat", e);
      return ResponseEntity.badRequest().body(Map.of("error", "Nao foi possivel enviar o arquivo"));
    }
  }
}
