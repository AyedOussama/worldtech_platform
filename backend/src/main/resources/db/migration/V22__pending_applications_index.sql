-- Lot 08 : file ADMIN des candidatures à examiner, toutes missions confondues, les plus récentes d'abord.
-- Additive : index partiel seulement, aucune donnée modifiée.
CREATE INDEX mission_application_submitted_idx ON app.mission_application(created_at DESC,application_id) WHERE state='SUBMITTED';
