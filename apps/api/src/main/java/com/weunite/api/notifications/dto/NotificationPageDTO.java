package com.weunite.api.notifications.dto;

import java.util.List;

/** Same page envelope as {@code CommentPageDTO}. */
public record NotificationPageDTO(
    List<NotificationDTO> content,
    int page,
    int size,
    long totalElements,
    int totalPages,
    boolean hasNext) {}
