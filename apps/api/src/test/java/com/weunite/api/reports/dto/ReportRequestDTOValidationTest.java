package com.weunite.api.reports.dto;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

import jakarta.validation.Validation;
import jakarta.validation.Validator;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

class ReportRequestDTOValidationTest {

  private final Validator validator = Validation.buildDefaultValidatorFactory().getValidator();

  @Test
  @DisplayName("Should accept every report type, in any case")
  void acceptsKnownTypes() {
    for (String type : new String[] {"POST", "comment", "Opportunity"}) {
      assertTrue(validator.validate(new ReportRequestDTO(type, 1L, "Spam")).isEmpty(), type);
    }
  }

  @Test
  @DisplayName("Should reject an unknown type instead of failing with a server error")
  void rejectsUnknownType() {
    var violations = validator.validate(new ReportRequestDTO("USER", 1L, "Spam"));

    assertEquals(1, violations.size());
    assertEquals("type", violations.iterator().next().getPropertyPath().toString());
  }

  @Test
  @DisplayName("Should require type and entityId")
  void requiresTypeAndEntityId() {
    assertEquals(2, validator.validate(new ReportRequestDTO(null, null, "Spam")).size());
    assertEquals(1, validator.validate(new ReportRequestDTO("POST", null, "Spam")).size());
  }
}
