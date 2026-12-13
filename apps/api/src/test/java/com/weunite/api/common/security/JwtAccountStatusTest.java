package com.weunite.api.common.security;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;

import com.weunite.api.common.security.service.JwtService;
import com.weunite.api.users.domain.Athlete;
import com.weunite.api.users.repository.AthleteRepository;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.security.oauth2.jwt.BadJwtException;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.transaction.annotation.Transactional;

/**
 * A JWT is valid for 15 days and there is no refresh endpoint, so banning or suspending a user must
 * also take effect on tokens that were already issued.
 */
@SpringBootTest
@Transactional
class JwtAccountStatusTest {

  @Autowired private JwtDecoder jwtDecoder;
  @Autowired private JwtService jwtService;
  @Autowired private AthleteRepository athleteRepository;

  private Athlete user(String name) {
    return athleteRepository.saveAndFlush(new Athlete(name, name, name + "@example.com", "p"));
  }

  @Test
  @DisplayName("A token of an active user is accepted")
  void activeUser() {
    Athlete user = user("active");

    assertEquals(
        user.getUsername(), jwtDecoder.decode(jwtService.generateToken(user)).getSubject());
  }

  @Test
  @DisplayName("A token issued before a permanent ban is rejected")
  void bannedUser() {
    Athlete user = user("banned");
    String token = jwtService.generateToken(user);
    user.setBanned(true);
    athleteRepository.saveAndFlush(user);

    assertThrows(BadJwtException.class, () -> jwtDecoder.decode(token));
  }

  @Test
  @DisplayName("A token is rejected while the suspension lasts")
  void suspendedUser() {
    Athlete user = user("suspended");
    String token = jwtService.generateToken(user);
    user.setSuspended(true);
    user.setSuspendedUntil(Instant.now().plus(2, ChronoUnit.DAYS));
    athleteRepository.saveAndFlush(user);

    assertThrows(BadJwtException.class, () -> jwtDecoder.decode(token));
  }

  @Test
  @DisplayName("A token works again once the suspension is over")
  void suspensionOver() {
    Athlete user = user("sus_over");
    user.setSuspended(true);
    user.setSuspendedUntil(Instant.now().minus(1, ChronoUnit.HOURS));
    athleteRepository.saveAndFlush(user);

    assertEquals(
        user.getUsername(), jwtDecoder.decode(jwtService.generateToken(user)).getSubject());
  }

  @Test
  @DisplayName("A token of a user that no longer exists is rejected")
  void deletedUser() {
    Athlete user = user("deleted");
    String token = jwtService.generateToken(user);
    athleteRepository.delete(user);
    athleteRepository.flush();

    assertThrows(BadJwtException.class, () -> jwtDecoder.decode(token));
  }
}
