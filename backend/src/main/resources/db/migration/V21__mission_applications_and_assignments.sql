-- Lot 08 : candidatures, réservation et confirmation d'une affectation unique, conditions acceptées figées.
-- Une mission sélectionnée sort de la découverte (filtre PUBLISHED) ; ses conditions restent les révisions append-only de V17.
ALTER TABLE app.mission DROP CONSTRAINT mission_state_check;
ALTER TABLE app.mission ALTER COLUMN state TYPE varchar(24);
ALTER TABLE app.mission ADD CONSTRAINT mission_state_check
    CHECK(state IN ('DRAFT','PUBLISHED','AWAITING_CONFIRMATION','PLANNED','EXPIRED'));
ALTER TABLE app.mission DROP CONSTRAINT mission_check1;
ALTER TABLE app.mission ADD CONSTRAINT mission_publication_consistency
    CHECK((state='DRAFT' AND financial_revision=-1 AND published_at IS NULL)
        OR (state<>'DRAFT' AND financial_revision>=0 AND published_at IS NOT NULL));

CREATE TABLE app.mission_application (
    application_id uuid PRIMARY KEY,
    account_id uuid NOT NULL, mission_id uuid NOT NULL,
    technician_user_id uuid NOT NULL REFERENCES app.app_user(user_id),
    state varchar(16) NOT NULL CHECK(state IN ('SUBMITTED','WITHDRAWN','SELECTED','NOT_SELECTED')),
    -- Révision des conditions vue par le technicien lors de sa dernière soumission.
    seen_financial_revision bigint NOT NULL CHECK(seen_financial_revision>=0),
    version bigint NOT NULL DEFAULT 0 CHECK(version>=0),
    created_at timestamptz NOT NULL, updated_at timestamptz NOT NULL,
    UNIQUE(mission_id,technician_user_id),
    UNIQUE(account_id,mission_id,application_id),
    FOREIGN KEY(account_id,mission_id) REFERENCES app.mission(account_id,mission_id),
    FOREIGN KEY(mission_id,seen_financial_revision) REFERENCES app.mission_financial_revision(mission_id,revision_number)
);
CREATE INDEX mission_application_mission_idx ON app.mission_application(mission_id,state,created_at,application_id);
CREATE INDEX mission_application_technician_idx ON app.mission_application(technician_user_id,updated_at,application_id);

CREATE TABLE app.mission_application_history (
    application_id uuid NOT NULL REFERENCES app.mission_application(application_id),
    sequence_number bigint NOT NULL CHECK(sequence_number>=0),
    state varchar(16) NOT NULL CHECK(state IN ('SUBMITTED','WITHDRAWN','SELECTED','NOT_SELECTED')),
    financial_revision bigint NOT NULL CHECK(financial_revision>=0),
    actor_user_id uuid NOT NULL REFERENCES app.app_user(user_id),
    occurred_at timestamptz NOT NULL,
    PRIMARY KEY(application_id,sequence_number)
);

CREATE TABLE app.mission_assignment (
    assignment_id uuid PRIMARY KEY,
    account_id uuid NOT NULL, mission_id uuid NOT NULL, application_id uuid NOT NULL,
    technician_user_id uuid NOT NULL REFERENCES app.app_user(user_id),
    state varchar(16) NOT NULL CHECK(state IN ('RESERVED','CONFIRMED','DECLINED','EXPIRED','RELEASED')),
    -- Révision courante au moment de la sélection ; la confirmation exige la révision courante au moment de l'accord.
    selected_financial_revision bigint NOT NULL CHECK(selected_financial_revision>=0),
    selected_by uuid NOT NULL REFERENCES app.app_user(user_id),
    reserved_at timestamptz NOT NULL, expires_at timestamptz NOT NULL CHECK(expires_at>reserved_at),
    decided_at timestamptz,
    -- Instantané des conditions acceptées : copie immuable de la révision confirmée.
    accepted_financial_revision bigint CHECK(accepted_financial_revision>=0),
    accepted_remuneration numeric(12,2) CHECK(accepted_remuneration>=0 AND accepted_remuneration<=9999999999.99),
    accepted_expenses numeric(12,2) CHECK(accepted_expenses IS NULL OR (accepted_expenses>=0 AND accepted_expenses<=9999999999.99)),
    accepted_currency char(3) CHECK(accepted_currency='EUR'),
    accepted_tax_basis varchar(2) CHECK(accepted_tax_basis='HT'),
    released_by uuid REFERENCES app.app_user(user_id),
    release_reason varchar(2000) CHECK(release_reason IS NULL OR length(trim(release_reason))>0),
    version bigint NOT NULL DEFAULT 0 CHECK(version>=0),
    FOREIGN KEY(account_id,mission_id) REFERENCES app.mission(account_id,mission_id),
    FOREIGN KEY(account_id,mission_id,application_id) REFERENCES app.mission_application(account_id,mission_id,application_id),
    FOREIGN KEY(mission_id,selected_financial_revision) REFERENCES app.mission_financial_revision(mission_id,revision_number),
    FOREIGN KEY(mission_id,accepted_financial_revision) REFERENCES app.mission_financial_revision(mission_id,revision_number),
    CHECK((state='RESERVED' AND decided_at IS NULL AND accepted_financial_revision IS NULL)
        OR (state IN ('DECLINED','EXPIRED') AND decided_at IS NOT NULL AND accepted_financial_revision IS NULL)
        OR (state='CONFIRMED' AND decided_at IS NOT NULL AND accepted_financial_revision IS NOT NULL)
        OR (state='RELEASED' AND decided_at IS NOT NULL)),
    CHECK((accepted_financial_revision IS NULL AND accepted_remuneration IS NULL AND accepted_expenses IS NULL
            AND accepted_currency IS NULL AND accepted_tax_basis IS NULL)
        OR (accepted_financial_revision IS NOT NULL AND accepted_remuneration IS NOT NULL
            AND accepted_currency IS NOT NULL AND accepted_tax_basis IS NOT NULL)),
    CHECK((state='RELEASED')=(released_by IS NOT NULL AND release_reason IS NOT NULL))
);
-- Invariant central : au plus une affectation réservée ou confirmée par mission.
CREATE UNIQUE INDEX mission_assignment_one_active_idx ON app.mission_assignment(mission_id) WHERE state IN ('RESERVED','CONFIRMED');
CREATE INDEX mission_assignment_mission_idx ON app.mission_assignment(mission_id,reserved_at,assignment_id);
CREATE INDEX mission_assignment_technician_idx ON app.mission_assignment(technician_user_id,reserved_at,assignment_id);
CREATE INDEX mission_assignment_due_idx ON app.mission_assignment(expires_at,assignment_id) WHERE state='RESERVED';

GRANT SELECT,INSERT ON app.mission_application,app.mission_application_history,app.mission_assignment TO maint_app;
GRANT UPDATE(state,seen_financial_revision,version,updated_at) ON app.mission_application TO maint_app;
GRANT UPDATE(state,decided_at,accepted_financial_revision,accepted_remuneration,accepted_expenses,accepted_currency,
    accepted_tax_basis,released_by,release_reason,version) ON app.mission_assignment TO maint_app;

ALTER TABLE app.business_event_outbox DROP CONSTRAINT business_event_outbox_event_kind_check;
ALTER TABLE app.business_event_outbox ADD CONSTRAINT business_event_outbox_event_kind_check
    CHECK(event_kind IN ('CONTRACT_REVISED','TICKET_CREATED','TICKET_CHANGED','TICKET_MESSAGE','TICKET_INTERNAL_NOTE',
        'MISSION_CREATED','MISSION_PUBLISHED','MISSION_REVISED',
        'APPLICATION_SUBMITTED','APPLICATION_WITHDRAWN','ASSIGNMENT_RESERVED','ASSIGNMENT_CONFIRMED',
        'ASSIGNMENT_DECLINED','ASSIGNMENT_EXPIRED','ASSIGNMENT_RELEASED','MISSION_EXPIRED'));
