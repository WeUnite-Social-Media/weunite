package com.weunite.api.common.time;

import static org.junit.jupiter.api.Assertions.assertEquals;

import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneOffset;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

class BusinessDateTest {

  @AfterEach
  void resetClock() {
    BusinessDate.useClockForTesting(null);
  }

  @Test
  @DisplayName("Late evening in São Paulo is still the same day, even when UTC already rolled over")
  void todayFollowsSaoPaulo() {
    Clock lateEvening = Clock.fixed(Instant.parse("2026-12-13T01:30:00Z"), ZoneOffset.UTC);
    Clock nextMorning = Clock.fixed(Instant.parse("2026-12-13T03:00:00Z"), ZoneOffset.UTC);

    assertEquals(LocalDate.of(2026, 12, 12), BusinessDate.today(lateEvening));
    assertEquals(LocalDate.of(2026, 12, 13), BusinessDate.today(nextMorning));
  }

  @Test
  @DisplayName("The pinned test clock drives today()")
  void pinnedClockDrivesToday() {
    BusinessDate.useClockForTesting(
        Clock.fixed(Instant.parse("2026-12-13T01:30:00Z"), ZoneOffset.UTC));

    assertEquals(LocalDate.of(2026, 12, 12), BusinessDate.today());
  }
}
