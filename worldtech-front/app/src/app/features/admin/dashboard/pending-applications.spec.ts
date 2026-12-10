import { describe, expect, it } from 'vitest';
import type { PendingApplicationView } from '../../../api/generated/types.gen';
import { candidatesSummary, groupPendingByMission, receivedLabel } from './pending-applications';

const NOW = Date.parse('2026-12-10T12:00:00Z');

function item(applicationId: string, missionId: string, createdAt: string, firstName: string): PendingApplicationView {
  return {
    applicationId, seenFinancialRevision: 1, createdAt,
    technician: { userId: `u-${applicationId}`, firstName, lastName: 'Durand', baseCity: 'Lyon', declaredSkills: [] },
    mission: {
      missionId, accountId: 'acc', siteId: 'site', title: `Mission ${missionId}`, publicLabel: 'Lyon 3e',
      windowStart: '2026-12-15T08:00:00Z', windowEnd: '2026-12-15T12:00:00Z', financialRevision: 1,
    },
  };
}

describe('groupPendingByMission', () => {
  const places = new Map([['m1', { accountName: 'Acme', siteName: 'Siège' }]]);

  it('regroupe par mission, la plus récemment sollicitée en premier', () => {
    const groups = groupPendingByMission([
      item('a1', 'm1', '2026-12-10T09:00:00Z', 'Alice'),
      item('a2', 'm2', '2026-12-10T10:00:00Z', 'Bruno'),
      item('a3', 'm1', '2026-12-10T11:00:00Z', 'Chloé'),
    ], places, () => false);
    expect(groups.map((group) => group.missionId)).toEqual(['m1', 'm2']);
    expect(groups[0]?.candidates.map((candidate) => candidate.name)).toEqual(['Chloé Durand', 'Alice Durand']);
    expect(groups[0]?.place).toBe('Acme · Siège');
    expect(groups[1]?.place).toBe('Lyon 3e');
  });

  it('signale les candidatures récentes au niveau de la mission', () => {
    const groups = groupPendingByMission([item('a1', 'm1', '2026-12-10T09:00:00Z', 'Alice')], places, (id) => id === 'a1');
    expect(groups[0]?.fresh).toBe(true);
    expect(groups[0]?.candidates[0]?.fresh).toBe(true);
  });
});

describe('receivedLabel', () => {
  it('exprime l’ancienneté de la candidature', () => {
    expect(receivedLabel('2026-12-10T11:59:40Z', NOW)).toBe('à l’instant');
    expect(receivedLabel('2026-12-10T11:48:00Z', NOW)).toBe('il y a 12 min');
    expect(receivedLabel('2026-12-10T09:00:00Z', NOW)).toBe('il y a 3 h');
    expect(receivedLabel('2026-12-08T09:00:00Z', NOW)).toMatch(/^le 8 déc/);
  });

  it('accorde le nombre de candidats', () => {
    expect(candidatesSummary(1)).toBe('1 candidat');
    expect(candidatesSummary(3)).toBe('3 candidats');
  });
});
