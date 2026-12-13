package com.weunite.api.reports.dto;

import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;

public record ReportRequestDTO(
    @NotNull(message = "O tipo da denuncia e obrigatorio")
        @Pattern(
            regexp = "(?i)POST|OPPORTUNITY|COMMENT",
            message = "Tipo de denuncia invalido. Use POST, OPPORTUNITY ou COMMENT")
        String type,
    @NotNull(message = "O id da entidade denunciada e obrigatorio") Long entityId,
    String reason) {}
