import type { MissionSummaryView } from '../../../api/generated/types.gen';

export type MissionQueueFilter = 'ALL' | 'DRAFT' | 'PUBLISHED' | 'EXPIRED';

export type MissionDisplayState = 'DRAFT' | 'PUBLISHED' | 'EXPIRED';

/**
 * Une mission dont la fenêtre est terminée ne doit plus être présentée comme
 * utile : elle est expirée et reste consultable dans son propre filtre.
 * Cela vaut aussi pour un brouillon périmé, qui ne peut plus être publié.
 */
export function isMissionExpired(
  mission: Pick<MissionSummaryView, 'state' | 'windowEnd'>,
  now: number = Date.now(),
): boolean {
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
