package com.weunite.api.service;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.weunite.api.opportunities.domain.Skill;
import com.weunite.api.opportunities.dto.SkillDTO;
import com.weunite.api.opportunities.repository.SkillRepository;
import com.weunite.api.users.domain.Athlete;
import com.weunite.api.users.domain.AthleteProfile;
import com.weunite.api.users.domain.ProfileMode;
import com.weunite.api.users.dto.UpdateUserRequestDTO;
import com.weunite.api.users.repository.AthleteProfileRepository;
import com.weunite.api.users.service.AthleteProfileService;
import java.time.LocalDate;
import java.util.List;
import java.util.Set;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

@ExtendWith(MockitoExtension.class)
class AthleteProfileServiceTest {

  @Mock private SkillRepository skillRepository;

  @Mock private AthleteProfileRepository athleteProfileRepository;

  @InjectMocks private AthleteProfileService athleteProfileService;

  @Test
  @DisplayName("Should update athlete profile values through split profile compatibility layer")
  void applyProfileUpdates() {
    Athlete athlete = new Athlete();
    UpdateUserRequestDTO requestDTO =
        new UpdateUserRequestDTO(
            null,
            null,
            null,
            null,
            1.88,
            83.5,
            " LEFT ",
            " FORWARD ",
            LocalDate.of(1999, 3, 12),
            null);

    athleteProfileService.applyProfileUpdates(athlete, requestDTO);

    assertEquals(1.88, athlete.getHeight());
    assertEquals(1.88, athlete.getProfile().getHeight());
    assertEquals(83.5, athlete.getWeight());
    assertEquals(83.5, athlete.getProfile().getWeight());
    assertEquals("LEFT", athlete.getFootDomain());
    assertEquals("LEFT", athlete.getProfile().getFootDomain());
    assertEquals("FORWARD", athlete.getPosition());
    assertEquals("FORWARD", athlete.getProfile().getPosition());
    assertEquals(LocalDate.of(1999, 3, 12), athlete.getBirthDate());
    assertEquals(LocalDate.of(1999, 3, 12), athlete.getProfile().getBirthDate());
    verify(athleteProfileRepository).save(athlete.getProfile());
  }

  @Test
  @DisplayName("Should resolve requested skills while ignoring blank skill names")
  void resolveRequestedSkills() {
    Athlete athlete = new Athlete();
    Skill existingSkill = new Skill("Speed");

    when(skillRepository.findByName("Speed")).thenReturn(existingSkill);
    when(skillRepository.findByName("Balance")).thenReturn(null);
    when(skillRepository.save(any(Skill.class)))
        .thenAnswer(invocation -> invocation.getArgument(0));

    UpdateUserRequestDTO requestDTO =
        new UpdateUserRequestDTO(
            null,
            null,
            null,
            null,
            null,
            null,
            " ",
            null,
            null,
            List.of(
                new SkillDTO(null, "Speed"),
                new SkillDTO(null, " "),
                new SkillDTO(null, "Balance")));

    athleteProfileService.applyProfileUpdates(athlete, requestDTO);

    assertNull(athlete.getFootDomain());
    assertEquals(
        List.of("Speed", "Balance"), athlete.getSkills().stream().map(Skill::getName).toList());
    verify(skillRepository).findByName("Speed");
    verify(skillRepository).findByName("Balance");
    verify(skillRepository, never()).findByName(" ");
    verify(athleteProfileRepository).save(any(AthleteProfile.class));
  }

  @Test
  @DisplayName("Should keep professional and athlete skills separate when changing profile mode")
  void updateProfessionalProfileSkillsSeparately() {
    Athlete athlete = new Athlete();
    Skill athleteSkill = new Skill("Drible");
    athlete.setSkills(Set.of(athleteSkill));

    when(skillRepository.findByName("Scouting")).thenReturn(null);
    when(skillRepository.save(any(Skill.class)))
        .thenAnswer(invocation -> invocation.getArgument(0));

    UpdateUserRequestDTO requestDTO =
        new UpdateUserRequestDTO(
            null,
            null,
            null,
            null,
            null,
            null,
            null,
            null,
            null,
            List.of(new SkillDTO(null, "Scouting")),
            ProfileMode.PROFESSIONAL);

    athleteProfileService.applyProfileUpdates(athlete, requestDTO);

    assertEquals(ProfileMode.PROFESSIONAL, athlete.getProfileMode());
    assertEquals(Set.of(athleteSkill), athlete.getSkills());
    assertEquals("Scouting", athlete.getProfessionalSkills().iterator().next().getName());
    assertTrue(
        athlete
            .getProfessionalSkills()
            .iterator()
            .next()
            .getCategories()
            .contains(com.weunite.api.opportunities.domain.SkillCategory.PROFESSIONAL));
    verify(athleteProfileRepository, never()).save(any(AthleteProfile.class));
  }

  @Test
  @DisplayName("Should prefer split profile values when resolving athlete profile reads")
  void resolveProfileReadsFromSplitProfile() {
    Athlete athlete = new Athlete();
    AthleteProfile profile = new AthleteProfile(athlete);
    profile.setHeight(1.91);
    profile.setWeight(86.4);
    profile.setFootDomain("LEFT");
    profile.setPosition("MIDFIELDER");
    profile.setBirthDate(LocalDate.of(1998, 5, 19));

    athlete.setProfile(profile);

    assertEquals(1.91, athleteProfileService.resolveHeight(athlete));
    assertEquals(86.4, athleteProfileService.resolveWeight(athlete));
    assertEquals("LEFT", athleteProfileService.resolveFootDomain(athlete));
    assertEquals("MIDFIELDER", athleteProfileService.resolvePosition(athlete));
    assertEquals(LocalDate.of(1998, 5, 19), athleteProfileService.resolveBirthDate(athlete));
  }

  @Test
  @DisplayName("Should not expose legacy subtype fields when split profile is missing")
  void ignoreLegacySubtypeFieldsWhenSplitProfileIsMissing() {
    Athlete athlete = new Athlete();

    assertNull(athlete.getProfile());
    assertNull(athleteProfileService.resolveHeight(athlete));
    assertNull(athleteProfileService.resolveWeight(athlete));
    assertNull(athleteProfileService.resolveFootDomain(athlete));
    assertNull(athleteProfileService.resolvePosition(athlete));
    assertNull(athleteProfileService.resolveBirthDate(athlete));
  }
}
