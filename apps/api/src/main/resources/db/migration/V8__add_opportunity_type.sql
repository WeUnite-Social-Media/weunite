ALTER TABLE opportunity
    ADD COLUMN opportunity_type VARCHAR(20) NOT NULL DEFAULT 'TRYOUT';

ALTER TABLE opportunity
    ADD CONSTRAINT ck_opportunity_type
        CHECK (opportunity_type IN ('TRYOUT', 'JOB'));

CREATE INDEX IF NOT EXISTS idx_opportunity_type_deleted
    ON opportunity (opportunity_type, deleted);
