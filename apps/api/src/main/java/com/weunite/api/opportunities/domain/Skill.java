package com.weunite.api.opportunities.domain;

import com.weunite.api.users.domain.Athlete;
import jakarta.persistence.*;
import java.util.HashSet;
import java.util.Set;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

@Setter
@Getter
@NoArgsConstructor
@Entity
public class Skill {

  public Skill(String name) {
    this.name = name;
  }

  @Id
  @GeneratedValue(strategy = GenerationType.IDENTITY)
  private Long id;

  @Column(unique = true, nullable = false)
  private String name;

  @ElementCollection
  @CollectionTable(name = "skill_categories", joinColumns = @JoinColumn(name = "skill_id"))
  @Column(name = "category", nullable = false, length = 20)
  @Enumerated(EnumType.STRING)
  private Set<SkillCategory> categories = new HashSet<>();

  @ManyToMany(mappedBy = "skills")
  private Set<Opportunity> opportunities = new HashSet<>();

  @ManyToMany(mappedBy = "skills")
  private Set<Athlete> athlete = new HashSet<>();

  @ManyToMany(mappedBy = "professionalSkills")
  private Set<Athlete> professionalAthletes = new HashSet<>();

  public void addCategory(SkillCategory category) {
    categories.add(category);
  }
}
