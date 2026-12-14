package com.weunite.api.auth.dto;

import com.weunite.api.common.validation.ValidPassword;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

/** Body of {@code POST /api/auth/reset-password}: the code only counts for this e-mail's user. */
public record ResetPasswordWithCodeRequestDTO(
    @NotBlank(message = "O e-mail não pode estar vazio") String email,
    @NotBlank(message = "O código não pode estar vazio")
        @Size(min = 6, max = 6, message = "O código deve ter 6 caracteres")
        String code,
    @NotBlank(message = "A nova senha não pode estar vazia") @ValidPassword String newPassword) {}
