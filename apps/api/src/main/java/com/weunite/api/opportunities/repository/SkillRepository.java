package com.weunite.api.opportunities.repository;

import com.weunite.api.opportunities.domain.Skill;
import com.weunite.api.opportunities.domain.SkillCategory;
import java.util.List;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface SkillRepository extends JpaRepository<Skill, Long> {

  Skill findByName(String name);

  List<Skill> findByAthleteUsername(String username);

  List<Skill> findAllByName(String name);

  List<Skill> findByOpportunitiesTitle(String title);

  @Query(
      "SELECT DISTINCT skill FROM Skill skill JOIN skill.categories category "
          + "WHERE category = :category ORDER BY skill.name")
  List<Skill> findAllByCategory(@Param("category") SkillCategory category);
}
