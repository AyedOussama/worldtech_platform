-- Replace the technician CV hyperlink with a private PDF uploaded through the API.
-- The binary is stored separately so dossier reads never load the document content.
ALTER TABLE app.technician_onboarding
    ADD COLUMN cv_file_name varchar(200),
    ADD COLUMN cv_content_type varchar(100),
    ADD COLUMN cv_size_bytes integer,
    ADD COLUMN cv_sha256 char(64),
    ADD COLUMN cv_uploaded_at timestamptz,
    ADD CONSTRAINT technician_onboarding_cv_metadata_complete CHECK (
        (cv_file_name IS NULL AND cv_content_type IS NULL AND cv_size_bytes IS NULL AND cv_sha256 IS NULL AND cv_uploaded_at IS NULL)
        OR (cv_file_name IS NOT NULL AND length(btrim(cv_file_name)) > 0 AND cv_content_type = 'application/pdf'
            AND cv_size_bytes BETWEEN 5 AND 5242880 AND cv_sha256 ~ '^[0-9a-f]{64}$' AND cv_uploaded_at IS NOT NULL)
    );
ALTER TABLE app.technician_onboarding DROP COLUMN cv_url;

ALTER TABLE app.technician_onboarding_history
    ADD COLUMN cv_file_name varchar(200),
    ADD COLUMN cv_content_type varchar(100),
    ADD COLUMN cv_size_bytes integer,
    ADD COLUMN cv_sha256 char(64),
    ADD COLUMN cv_uploaded_at timestamptz,
    ADD CONSTRAINT technician_onboarding_history_cv_metadata_complete CHECK (
        (cv_file_name IS NULL AND cv_content_type IS NULL AND cv_size_bytes IS NULL AND cv_sha256 IS NULL AND cv_uploaded_at IS NULL)
        OR (cv_file_name IS NOT NULL AND length(btrim(cv_file_name)) > 0 AND cv_content_type = 'application/pdf'
            AND cv_size_bytes BETWEEN 5 AND 5242880 AND cv_sha256 ~ '^[0-9a-f]{64}$' AND cv_uploaded_at IS NOT NULL)
    );
ALTER TABLE app.technician_onboarding_history DROP COLUMN cv_url;
ALTER TABLE app.technician_onboarding_history DROP CONSTRAINT technician_onboarding_history_action_check;
ALTER TABLE app.technician_onboarding_history ADD CONSTRAINT technician_onboarding_history_action_check
    CHECK (action IN ('CREATED','DRAFT_SAVED','CV_UPLOADED','SUBMITTED','NEEDS_INFORMATION','APPROVED','REJECTED'));

CREATE TABLE app.technician_cv_document (
    dossier_id uuid PRIMARY KEY REFERENCES app.technician_onboarding(dossier_id) ON DELETE CASCADE,
    content bytea NOT NULL CHECK (octet_length(content) BETWEEN 5 AND 5242880),
    uploaded_at timestamptz NOT NULL
);
GRANT SELECT,INSERT,UPDATE ON app.technician_cv_document TO maint_app;
