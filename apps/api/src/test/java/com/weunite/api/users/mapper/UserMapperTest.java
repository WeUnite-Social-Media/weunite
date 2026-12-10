package com.weunite.api.users.mapper;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;

import com.weunite.api.opportunities.domain.Skill;
import com.weunite.api.opportunities.dto.SkillDTO;
import com.weunite.api.users.domain.Athlete;
import com.weunite.api.users.domain.AthleteProfile;
import com.weunite.api.users.domain.Company;
import com.weunite.api.users.domain.CompanyProfile;
import com.weunite.api.users.domain.ProfileMode;
import com.weunite.api.users.dto.UserDTO;
import com.weunite.api.users.service.AthleteProfileService;
import com.weunite.api.users.service.CompanyProfileService;
import java.time.LocalDate;
import java.util.List;
import java.util.Set;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.mapstruct.factory.Mappers;
import org.springframework.test.util.ReflectionTestUtils;

class UserMapperTest {

  private final UserMapper mapper = Mappers.getMapper(UserMapper.class);

  @BeforeEach
  void setUp() {
    ReflectionTestUtils.setField(
        mapper, "athleteProfileService", new AthleteProfileService(null, null));
    ReflectionTestUtils.setField(mapper, "companyProfileService", new CompanyProfileService());
  }

  @Test
  @DisplayName("Should prefer split athlete profile values when mapping user profile fields")
  void mapAthleteFieldsFromSplitProfile() {
    Athlete athlete = new Athlete();
    AthleteProfile profile = new AthleteProfile(athlete);
    profile.setHeight(1.91);
    profile.setWeight(86.4);
    profile.setFootDomain("LEFT");
    profile.setPosition("MIDFIELDER");
    profile.setBirthDate(LocalDate.of(1998, 5, 19));

    athlete.setProfile(profile);

    assertEquals(1.91, mapper.mapHeight(athlete));
    assertEquals(86.4, mapper.mapWeight(athlete));
    assertEquals("LEFT", mapper.mapFootDomain(athlete));
    assertEquals("MIDFIELDER", mapper.mapPosition(athlete));
    assertEquals(LocalDate.of(1998, 5, 19), mapper.mapBirthDate(athlete));
  }

  @Test
  @DisplayName("Should not map legacy athlete subtype fields when split profile is missing")
  void ignoreLegacyAthleteFieldsWhenSplitProfileIsMissing() {
    Athlete athlete = new Athlete();

    assertNull(athlete.getProfile());
    assertNull(mapper.mapHeight(athlete));
    assertNull(mapper.mapWeight(athlete));
    assertNull(mapper.mapFootDomain(athlete));
    assertNull(mapper.mapPosition(athlete));
    assertNull(mapper.mapBirthDate(athlete));
  }

  @Test
  @DisplayName("Should expose only the active profile skills and preserve both skill sets")
  void mapActiveProfileModeAndSkills() {
    Athlete athlete = new Athlete();
    athlete.setProfileMode(ProfileMode.PROFESSIONAL);

    Skill athleteSkill = new Skill("Drible");
    athleteSkill.setId(1L);
    Skill professionalSkill = new Skill("Scouting");
    professionalSkill.setId(2L);
    athlete.setSkills(Set.of(athleteSkill));
    athlete.setProfessionalSkills(Set.of(professionalSkill));

    UserDTO mapped = mapper.toUserDTO(athlete);

    assertEquals(ProfileMode.PROFESSIONAL, mapped.profileMode());
    assertEquals(List.of(new SkillDTO(2L, "Scouting")), mapped.skills());
    assertEquals(List.of(new SkillDTO(1L, "Drible")), mapped.athleteSkills());
    assertEquals(
        List.of(new SkillDTO(2L, "Scouting")), mapped.professionalSkills());
  }

  @Test
  @DisplayName("Should prefer split company profile values when mapping company identifier")
  void mapCompanyCnpjFromSplitProfile() {
    Company company = new Company();
    CompanyProfile profile = new CompanyProfile(company);
    profile.setCNPJ("12345678000199");
    company.setProfile(profile);

    assertEquals("12345678000199", mapper.mapCnpj(company));
  }

  @Test
  @DisplayName("Should not map legacy company identifier when split profile is missing")
  void ignoreLegacyCompanyCnpjWhenSplitProfileIsMissing() {
    Company company = new Company();

    assertNull(company.getProfile());
    assertNull(mapper.mapCnpj(company));
  }
}
