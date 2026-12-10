import { Injectable, inject } from '@angular/core';
import { forkJoin, from, of, type Observable } from 'rxjs';
import { map, mergeMap, toArray } from 'rxjs/operators';
import type { AdmissionSummary, MissionSummaryView } from '../../../api/generated/types.gen';
import { AdminDirectoryApi } from '../directory/admin-directory-api';
import { PENDING_STATES } from '../directory/admin-directory';
import { AdminMissionApi } from '../missions/admin-mission-api';
import { missionDisplayState } from '../missions/mission-status';
import type { MissionPlace } from './pending-applications';

/** Mission rattachée au compte et au site qui la portent, pour l'affichage transverse. */
export interface DashboardMission {
  readonly mission: MissionSummaryView;
  readonly accountName: string;
  readonly siteName: string;
}

export interface MissionOverview {
  readonly draft: number;
  /** Missions encore utiles hors brouillon : publiées, en attente de confirmation ou planifiées. */
  readonly published: number;
  /** Réservations dont la confirmation du technicien est attendue. */
  readonly awaiting: number;
  readonly expired: number;
  /** Missions actives, les plus proches d'abord. */
  readonly upcoming: readonly DashboardMission[];
}

export interface DashboardSnapshot {
  readonly missions: MissionOverview;
  readonly technicians: { readonly pending: number; readonly approved: number };
  readonly clients: { readonly pending: number; readonly accounts: number };
  /** Compte et site de chaque mission connue, pour nommer les missions de la file des candidatures. */
  readonly places: ReadonlyMap<string, MissionPlace>;
}

/** Limite volontaire : le tableau de bord résume, la page Missions détaille. */
export const UPCOMING_LIMIT = 5;
/** Appels de missions simultanés (un par site) pour ne pas saturer l'API. */
const SITE_CONCURRENCY = 4;

export function summarizeMissions(entries: readonly DashboardMission[], now: number = Date.now()): MissionOverview {
  let draft = 0;
  let published = 0;
  let expired = 0;
  let awaiting = 0;
  const active: DashboardMission[] = [];
  for (const entry of entries) {
    const state = missionDisplayState(entry.mission, now);
    if (state === 'DRAFT') draft++;
    else if (state === 'EXPIRED') expired++;
    else {
      published++;
      if (state === 'AWAITING_CONFIRMATION') awaiting++;
      active.push(entry);
    }
  }
  const upcoming = active
    .sort((a, b) => new Date(a.mission.windowStart).getTime() - new Date(b.mission.windowStart).getTime())
    .slice(0, UPCOMING_LIMIT);
  return { draft, published, awaiting, expired, upcoming };
}

function countAll(groups: readonly (readonly AdmissionSummary[])[]): number {
  return groups.reduce((total, group) => total + group.length, 0);
}

@Injectable({ providedIn: 'root' })
export class AdminDashboardData {
  private readonly directory = inject(AdminDirectoryApi);
  private readonly missionApi = inject(AdminMissionApi);

  load(): Observable<DashboardSnapshot> {
    return forkJoin({
      entries: this.missions(),
      techniciansPending: forkJoin(PENDING_STATES.map((state) => this.directory.technicians(state))),
      techniciansApproved: this.directory.technicians('APPROVED'),
      clientsPending: forkJoin(PENDING_STATES.map((state) => this.directory.clients(state))),
      accounts: this.directory.clientAccounts(),
    }).pipe(map((result) => ({
      missions: summarizeMissions(result.entries),
      places: new Map(result.entries.map((entry) => [entry.mission.missionId, { accountName: entry.accountName, siteName: entry.siteName }])),
      technicians: { pending: countAll(result.techniciansPending), approved: result.techniciansApproved.length },
      clients: { pending: countAll(result.clientsPending), accounts: result.accounts.total },
    })));
  }

  /** Comptes → sites → missions, avec un nombre borné d'appels simultanés. */
  private missions(): Observable<readonly DashboardMission[]> {
    return this.missionApi.accounts().pipe(
      mergeMap((accounts) => accounts.items.length === 0 ? of([]) : forkJoin(accounts.items.map((account) =>
        this.missionApi.sites(account.accountId).pipe(map((sites) => sites.items
          .filter((site) => !site.archived)
          .map((site) => ({ account, site }))))))),
      map((groups) => groups.flat()),
      mergeMap((pairs) => from(pairs).pipe(
        mergeMap(({ account, site }) => this.missionApi.missions(account.accountId, site.siteId).pipe(
          map((page) => page.items.map((mission) => ({
            mission,
            accountName: account.displayName,
            siteName: site.profile.name?.trim() || 'Site sans nom',
          })))), SITE_CONCURRENCY),
        toArray(),
        map((groups) => groups.flat()),
      )),
    );
  }
}
