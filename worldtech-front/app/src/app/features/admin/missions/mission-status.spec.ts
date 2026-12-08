import { describe, expect, it } from 'vitest';
import { isMissionExpired, matchesMissionFilter, missionDisplayState } from './mission-status';

const now = Date.parse('2026-12-08T10:00:00.000Z');

function mission(state: 'DRAFT' | 'PUBLISHED', windowEnd: string) {
  return { state, windowEnd } as const;
}

describe('mission queue status', () => {
  it('keeps a draft with a future window in the pending queue', () => {
    const draft = mission('DRAFT', '2026-12-08T12:00:00.000Z');
    expect(isMissionExpired(draft, now)).toBe(false);
    expect(missionDisplayState(draft, now)).toBe('DRAFT');
    expect(matchesMissionFilter(draft, 'ALL', now)).toBe(true);
    expect(matchesMissionFilter(draft, 'DRAFT', now)).toBe(true);
  });

  it('marks any mission whose window has ended as expired, including a stale draft', () => {
    const expired = mission('PUBLISHED', '2026-11-25T12:00:00.000Z');
    const staleDraft = mission('DRAFT', '2026-11-18T11:00:00.000Z');
    for (const item of [expired, staleDraft]) {
      expect(isMissionExpired(item, now)).toBe(true);
      expect(missionDisplayState(item, now)).toBe('EXPIRED');
      expect(matchesMissionFilter(item, 'ALL', now)).toBe(false);
      expect(matchesMissionFilter(item, 'DRAFT', now)).toBe(false);
      expect(matchesMissionFilter(item, 'PUBLISHED', now)).toBe(false);
      expect(matchesMissionFilter(item, 'EXPIRED', now)).toBe(true);
    }
  });

  it('keeps a published mission with a future window in the active queue', () => {
    const active = mission('PUBLISHED', '2026-12-08T12:00:00.000Z');
    expect(isMissionExpired(active, now)).toBe(false);
    expect(missionDisplayState(active, now)).toBe('PUBLISHED');
    expect(matchesMissionFilter(active, 'ALL', now)).toBe(true);
    expect(matchesMissionFilter(active, 'PUBLISHED', now)).toBe(true);
    expect(matchesMissionFilter(active, 'EXPIRED', now)).toBe(false);
  });

  it('treats the exact end of the window as expired', () => {
    const boundary = mission('PUBLISHED', new Date(now).toISOString());
    expect(isMissionExpired(boundary, now)).toBe(true);
  });
});
