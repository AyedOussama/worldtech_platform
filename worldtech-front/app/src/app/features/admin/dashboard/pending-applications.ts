import type { PendingApplicationView } from '../../../api/generated/types.gen';
import { candidateName } from '../missions/assignment-view';

/** Nom du compte et du site d'une mission, connus du tableau de bord (la file ne les porte pas). */
export interface MissionPlace {
  readonly accountName: string;
  readonly siteName: string;
}

export interface PendingCandidate {
  readonly applicationId: string;
  readonly name: string;
  readonly city: string | null;
  readonly createdAt: string;
  /** Apparue depuis le chargement précédent : signalée « Nouvelle ». */
  readonly fresh: boolean;
}

/** Une mission à affecter et ses candidats, du plus récent au plus ancien. */
export interface PendingMissionGroup {
  readonly missionId: string;
  readonly accountId: string;
  readonly siteId: string;
  readonly title: string;
  readonly place: string;
  readonly windowStart: string;
  readonly windowEnd: string;
  readonly latestAt: string;
  readonly candidates: readonly PendingCandidate[];
  readonly fresh: boolean;
}

/**
 * Regroupe la file par mission : l'ADMIN choisit un technicien pour une mission, pas une ligne isolée.
 * L'ordre suit la candidature la plus récente ; `isFresh` signale les arrivées récentes.
 */
export function groupPendingByMission(
  items: readonly PendingApplicationView[],
  places: ReadonlyMap<string, MissionPlace>,
  isFresh: (applicationId: string) => boolean,
): readonly PendingMissionGroup[] {
  const groups = new Map<string, { head: PendingApplicationView; candidates: PendingCandidate[] }>();
  for (const item of items) {
    const candidate: PendingCandidate = {
      applicationId: item.applicationId,
      name: candidateName(item.technician),
      city: item.technician.baseCity?.trim() || null,
      createdAt: item.createdAt,
      fresh: isFresh(item.applicationId),
    };
    const group = groups.get(item.mission.missionId);
    if (group) group.candidates.push(candidate);
    else groups.set(item.mission.missionId, { head: item, candidates: [candidate] });
  }
  return [...groups.values()].map(({ head, candidates }) => {
    const sorted = [...candidates].sort((a, b) => Date.parse(b.createdAt) - Date.parse(a.createdAt));
    const mission = head.mission;
    const located = places.get(mission.missionId);
    const label = mission.publicLabel?.trim();
    return {
      missionId: mission.missionId,
      accountId: mission.accountId,
      siteId: mission.siteId,
      title: mission.title,
      place: located ? `${located.accountName} · ${located.siteName}` : (label || 'Site non chargé'),
      windowStart: mission.windowStart,
      windowEnd: mission.windowEnd,
      latestAt: sorted[0]?.createdAt ?? head.createdAt,
      candidates: sorted,
      fresh: sorted.some((candidate) => candidate.fresh),
    };
  }).sort((a, b) => Date.parse(b.latestAt) - Date.parse(a.latestAt));
}

/** « à l'instant », « il y a 12 min », « il y a 3 h », puis la date. */
export function receivedLabel(createdAt: string, now: number = Date.now()): string {
  const minutes = Math.floor((now - Date.parse(createdAt)) / 60_000);
  if (minutes < 1) return 'à l’instant';
  if (minutes < 60) return `il y a ${minutes} min`;
  const hours = Math.floor(minutes / 60);
  if (hours < 24) return `il y a ${hours} h`;
  return `le ${new Intl.DateTimeFormat('fr-FR', { day: 'numeric', month: 'short' }).format(new Date(createdAt))}`;
}

export function candidatesSummary(count: number): string {
  return count > 1 ? `${count} candidats` : '1 candidat';
}
