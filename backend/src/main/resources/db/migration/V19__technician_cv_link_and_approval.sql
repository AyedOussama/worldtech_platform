-- The technician profile now requires an HTTPS CV link reviewed by an administrator.
-- The previous global approval gate is replaced by that explicit profile requirement and admin decision.
ALTER TABLE app.technician_onboarding ADD COLUMN cv_url varchar(500)
    CHECK (cv_url IS NULL OR (cv_url LIKE 'https://%' AND length(cv_url)<=500));
ALTER TABLE app.technician_onboarding_history ADD COLUMN cv_url varchar(500)
    CHECK (cv_url IS NULL OR (cv_url LIKE 'https://%' AND length(cv_url)<=500));

ALTER TABLE app.technician_onboarding DROP CONSTRAINT technician_evidence_required;
ALTER TABLE app.technician_onboarding_history DROP CONSTRAINT technician_evidence_history_required;
