ALTER TABLE tb_user
    ADD COLUMN profile_mode VARCHAR(20) NOT NULL DEFAULT 'ATHLETE';

ALTER TABLE tb_user
    ADD CONSTRAINT ck_user_profile_mode
        CHECK (profile_mode IN ('ATHLETE', 'PROFESSIONAL'));

CREATE TABLE skill_categories (
    skill_id BIGINT NOT NULL REFERENCES skill(id) ON DELETE CASCADE,
    category VARCHAR(20) NOT NULL,
    CONSTRAINT ck_skill_category CHECK (category IN ('ATHLETE', 'PROFESSIONAL')),
    PRIMARY KEY (skill_id, category)
);

CREATE TABLE user_professional_skills (
    user_id BIGINT NOT NULL REFERENCES tb_user(id) ON DELETE CASCADE,
    skill_id BIGINT NOT NULL REFERENCES skill(id) ON DELETE CASCADE,
    PRIMARY KEY (user_id, skill_id)
);

INSERT INTO skill_categories (skill_id, category)
SELECT DISTINCT s.id, 'ATHLETE'
FROM skill s
WHERE EXISTS (SELECT 1 FROM user_skills us WHERE us.skill_id = s.id)
   OR EXISTS (
       SELECT 1
       FROM opportunity_skills os
       JOIN opportunity o ON o.id = os.opportunity_id
       WHERE os.skills_id = s.id AND o.opportunity_type = 'TRYOUT'
   )
   OR NOT EXISTS (
       SELECT 1
       FROM opportunity_skills os
       JOIN opportunity o ON o.id = os.opportunity_id
       WHERE os.skills_id = s.id AND o.opportunity_type = 'JOB'
   );

INSERT INTO skill_categories (skill_id, category)
SELECT DISTINCT s.id, 'PROFESSIONAL'
FROM skill s
JOIN opportunity_skills os ON os.skills_id = s.id
JOIN opportunity o ON o.id = os.opportunity_id
WHERE o.opportunity_type = 'JOB'
  AND NOT EXISTS (
      SELECT 1
      FROM skill_categories sc
      WHERE sc.skill_id = s.id AND sc.category = 'PROFESSIONAL'
  );

INSERT INTO skill (name)
SELECT candidate.name
FROM (
    SELECT 'Aceleração' AS name
    UNION ALL SELECT 'Agilidade'
    UNION ALL SELECT 'Antecipação'
    UNION ALL SELECT 'Cabeceio'
    UNION ALL SELECT 'Condução de bola'
    UNION ALL SELECT 'Cruzamento'
    UNION ALL SELECT 'Desarme'
    UNION ALL SELECT 'Drible'
    UNION ALL SELECT 'Finalização'
    UNION ALL SELECT 'Força física'
    UNION ALL SELECT 'Jogo aéreo'
    UNION ALL SELECT 'Marcação'
    UNION ALL SELECT 'Passe curto'
    UNION ALL SELECT 'Passe longo'
    UNION ALL SELECT 'Posicionamento'
    UNION ALL SELECT 'Resistência física'
    UNION ALL SELECT 'Visão de jogo'
    UNION ALL SELECT 'Velocidade'
    UNION ALL SELECT 'Defesa de chutes'
    UNION ALL SELECT 'Reflexos'
    UNION ALL SELECT 'Saída do gol'
) candidate
WHERE NOT EXISTS (SELECT 1 FROM skill existing WHERE existing.name = candidate.name);

INSERT INTO skill_categories (skill_id, category)
SELECT id, 'ATHLETE'
FROM skill
WHERE name IN (
    'Aceleração', 'Agilidade', 'Antecipação', 'Cabeceio', 'Condução de bola',
    'Cruzamento', 'Desarme', 'Drible', 'Finalização', 'Força física',
    'Jogo aéreo', 'Marcação', 'Passe curto', 'Passe longo', 'Posicionamento',
    'Resistência física', 'Visão de jogo', 'Velocidade', 'Defesa de chutes',
    'Reflexos', 'Saída do gol'
)
  AND NOT EXISTS (
      SELECT 1
      FROM skill_categories sc
      WHERE sc.skill_id = skill.id AND sc.category = 'ATHLETE'
  );

INSERT INTO skill (name)
SELECT candidate.name
FROM (
    SELECT 'Análise de dados esportivos' AS name
    UNION ALL SELECT 'Análise de desempenho'
    UNION ALL SELECT 'Análise de vídeo'
    UNION ALL SELECT 'Captação de talentos'
    UNION ALL SELECT 'Comunicação'
    UNION ALL SELECT 'Coordenação técnica'
    UNION ALL SELECT 'Fisioterapia esportiva'
    UNION ALL SELECT 'Formação de base'
    UNION ALL SELECT 'Observação técnica'
    UNION ALL SELECT 'Periodização'
    UNION ALL SELECT 'Planejamento esportivo'
    UNION ALL SELECT 'Preparação física'
    UNION ALL SELECT 'Prevenção de lesões'
    UNION ALL SELECT 'Psicologia esportiva'
    UNION ALL SELECT 'Scouting'
    UNION ALL SELECT 'Tática'
    UNION ALL SELECT 'Treinamento de goleiros'
    UNION ALL SELECT 'Treinamento técnico'
) candidate
WHERE NOT EXISTS (SELECT 1 FROM skill existing WHERE existing.name = candidate.name);

INSERT INTO skill_categories (skill_id, category)
SELECT id, 'PROFESSIONAL'
FROM skill
WHERE name IN (
    'Análise de dados esportivos', 'Análise de desempenho', 'Análise de vídeo',
    'Captação de talentos', 'Comunicação', 'Coordenação técnica',
    'Fisioterapia esportiva', 'Formação de base', 'Observação técnica',
    'Periodização', 'Planejamento esportivo', 'Preparação física',
    'Prevenção de lesões', 'Psicologia esportiva', 'Scouting', 'Tática',
    'Treinamento de goleiros', 'Treinamento técnico'
)
  AND NOT EXISTS (
      SELECT 1
      FROM skill_categories sc
      WHERE sc.skill_id = skill.id AND sc.category = 'PROFESSIONAL'
  );
