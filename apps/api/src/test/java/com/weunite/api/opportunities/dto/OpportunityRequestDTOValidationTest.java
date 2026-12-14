package com.weunite.api.opportunities.dto;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

import com.weunite.api.common.time.BusinessDate;
import com.weunite.api.opportunities.domain.Skill;
import jakarta.validation.ConstraintViolation;
import jakarta.validation.Validation;
import jakarta.validation.Validator;
import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneOffset;
import java.util.Set;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

class OpportunityRequestDTOValidationTest {

  private final Validator validator = Validation.buildDefaultValidatorFactory().getValidator();

  @BeforeEach
  void pinClockToLateEveningInSaoPaulo() {
    // 22:30 on 12/12 in São Paulo; UTC is already 13/12.
    BusinessDate.useClockForTesting(
        Clock.fixed(Instant.parse("2026-12-13T01:30:00Z"), ZoneOffset.UTC));
  }

  @AfterEach
  void resetClock() {
    BusinessDate.useClockForTesting(null);
  }

  @Test
  @DisplayName("An opportunity can still be created to end today late in the evening")
  void acceptsDeadlineTodayInSaoPaulo() {
    assertTrue(validator.validate(request(LocalDate.of(2026, 12, 12))).isEmpty());
  }

  @Test
  @DisplayName("A deadline before today in São Paulo is refused")
  void refusesDeadlineInThePast() {
    Set<ConstraintViolation<OpportunityRequestDTO>> violations =
        validator.validate(request(LocalDate.of(2026, 12, 11)));

    assertEquals(1, violations.size());
    assertEquals("dateEnd", violations.iterator().next().getPropertyPath().toString());
  }

  private static OpportunityRequestDTO request(LocalDate dateEnd) {
    Skill skill = new Skill("Finalização");
    return new OpportunityRequestDTO(
        "Peneira Sub-20", "Avaliação técnica para a base", "Santos, SP", dateEnd, Set.of(skill));
  }
}
