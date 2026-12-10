import type { MissionSummaryView } from '../../../api/generated/types.gen';
import { summarizeMissions, UPCOMING_LIMIT, type DashboardMission } from './admin-dashboard-data';

const NOW = Date.parse('2026-12-09T10:00:00Z');

function entry(id: string, state: MissionSummaryView['state'], windowStart: string, windowEnd: string): DashboardMission {
  return {
    mission: { missionId: id, state, windowStart, windowEnd } as MissionSummaryView,
    accountName: 'Compte',
    siteName: 'Site',
  };
}

describe('summarizeMissions', () => {
  it('compte brouillons, publiées actives et expirées sans les confondre', () => {
    const overview = summarizeMissions([
      entry('draft', 'DRAFT', '2026-12-10T08:00:00Z', '2026-12-10T12:00:00Z'),
      entry('live', 'PUBLISHED', '2026-12-11T08:00:00Z', '2026-12-11T12:00:00Z'),
      entry('old-published', 'PUBLISHED', '2026-11-18T08:00:00Z', '2026-11-18T12:00:00Z'),
      entry('old-draft', 'DRAFT', '2026-11-19T08:00:00Z', '2026-11-19T12:00:00Z'),
    ], NOW);

    expect(overview.draft).toBe(1);
    expect(overview.published).toBe(1);
    expect(overview.expired).toBe(2);
    expect(overview.upcoming.map((item) => item.mission.missionId)).toEqual(['live']);
  });

  it('trie les prochaines missions par début de fenêtre et les limite', () => {
    const entries = Array.from({ length: UPCOMING_LIMIT + 2 }, (_, index) =>
      entry(`m${index}`, 'PUBLISHED', `2026-12-${String(20 - index).padStart(2, '0')}T08:00:00Z`, '2026-12-31T12:00:00Z'));

    const overview = summarizeMissions(entries, NOW);

    expect(overview.upcoming).toHaveLength(UPCOMING_LIMIT);
    expect(overview.upcoming[0]?.mission.missionId).toBe(`m${UPCOMING_LIMIT + 1}`);
  });

  it('renvoie un résumé vide sans mission', () => {
    expect(summarizeMissions([], NOW)).toEqual({ draft: 0, published: 0, awaiting: 0, expired: 0, upcoming: [] });
  });
});
