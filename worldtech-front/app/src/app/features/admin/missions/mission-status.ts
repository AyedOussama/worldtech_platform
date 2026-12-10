import type { MissionSummaryView } from '../../../api/generated/types.gen';

export type MissionState = MissionSummaryView['state'];

export type MissionQueueFilter = 'ALL' | 'DRAFT' | 'PUBLISHED' | 'AWAITING_CONFIRMATION' | 'PLANNED' | 'EXPIRED';

export type MissionDisplayState = MissionState;

/**
 * Une mission dont la fenêtre est terminée ne doit plus être présentée comme
 * utile : elle est expirée et reste consultable dans son propre filtre.
 * Cela vaut aussi pour un brouillon périmé, qui ne peut plus être publié.
 * Une mission planifiée reste planifiée : son exécution relève du lot 10.
 */
export function isMissionExpired(
  mission: Pick<MissionSummaryView, 'state' | 'windowEnd'>,
  now: number = Date.now(),
): boolean {
  if (mission.state === 'EXPIRED') return true;
  if (mission.state === 'PLANNED') return false;
  return new Date(mission.windowEnd).getTime() <= now;
}

export function missionDisplayState(
  mission: Pick<MissionSummaryView, 'state' | 'windowEnd'>,
  now: number = Date.now(),
): MissionDisplayState {
  if (isMissionExpired(mission, now)) return 'EXPIRED';
  return mission.state;
}

export function matchesMissionFilter(
  mission: Pick<MissionSummaryView, 'state' | 'windowEnd'>,
  filter: MissionQueueFilter,
  now: number = Date.now(),
): boolean {
  const state = missionDisplayState(mission, now);
  // « Toutes » regroupe les missions encore utiles ; les expirées ont leur filtre.
  return filter === 'ALL' ? state !== 'EXPIRED' : state === filter;
}

/** Les conditions restent révisables jusqu'à la confirmation du technicien (décision du 09/12/2026). */
export function isFinanciallyRevisable(state: MissionState): boolean {
  return state === 'DRAFT' || state === 'PUBLISHED' || state === 'AWAITING_CONFIRMATION';
}

export function missionStateLabel(state: MissionDisplayState): string {
  switch (state) {
    case 'DRAFT': return 'Brouillon';
    case 'PUBLISHED': return 'Publiée';
    case 'AWAITING_CONFIRMATION': return 'Confirmation attendue';
    case 'PLANNED': return 'Planifiée';
    case 'EXPIRED': return 'Expirée';
  }
}
