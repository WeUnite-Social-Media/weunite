package com.weunite.api.common.time;

import java.time.Clock;
import java.time.LocalDate;
import java.time.ZoneId;

/**
 * "Today" as the users see it. Deadlines such as an opportunity's {@code dateEnd} are calendar days
 * in Brazil, but the API runs in containers whose default zone is UTC: from 21:00 in São Paulo,
 * {@code LocalDate.now()} there is already tomorrow, so an opportunity ending today was treated as
 * past. Compare such dates against {@link #today()} instead.
 */
public final class BusinessDate {

  public static final ZoneId ZONE = ZoneId.of("America/Sao_Paulo");

  private static Clock clock = Clock.systemUTC();

  private BusinessDate() {}

  public static LocalDate today() {
    return today(clock);
  }

  public static LocalDate today(Clock source) {
    return LocalDate.now(source.withZone(ZONE));
  }

  /** Pins "now" in tests; pass {@code null} to go back to the system clock. */
  public static void useClockForTesting(Clock testClock) {
    clock = testClock != null ? testClock : Clock.systemUTC();
  }
}
