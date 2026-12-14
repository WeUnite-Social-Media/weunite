package com.weunite.api.auth.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

/**
 * Body of {@code POST /api/auth/verify-email} and {@code POST /api/auth/verify-reset-token}: the
 * e-mail travels in the body (not in the path, where URL logs, history and Referer would keep it).
 */
public record VerifyCodeRequestDTO(
    @NotBlank(message = "O e-mail não pode estar vazio") String email,
    @NotBlank(message = "O código não pode estar vazio")
        @Size(min = 6, max = 6, message = "O código deve ter 6 caracteres")
        String code) {}
