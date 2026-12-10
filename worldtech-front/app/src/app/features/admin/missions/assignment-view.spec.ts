import { describe, expect, it } from 'vitest';
import {
  assignmentFailureMessage,
  canOfferSelection,
  candidateName,
  deadlineHint,
  matchingSkills,
  validateConfirmationHours,
  validateReleaseReason,
} from './assignment-view';
import { isFinanciallyRevisable, matchesMissionFilter, missionDisplayState } from './mission-status';

const now = Date.parse('2026-12-09T10:00:00.000Z');
const later = '2026-12-10T09:00:00.000Z';
const earlier = '2026-12-09T09:00:00.000Z';

describe('selection offered by the admin interface', () => {
  it('is offered only for a submitted application on a published mission whose window has not started', () => {
    expect(canOfferSelection('PUBLISHED', later, { state: 'SUBMITTED' }, now)).toBe(true);
    expect(canOfferSelection('PUBLISHED', earlier, { state: 'SUBMITTED' }, now)).toBe(false);
    expect(canOfferSelection('PUBLISHED', new Date(now).toISOString(), { state: 'SUBMITTED' }, now)).toBe(false);
    for (const state of ['DRAFT', 'AWAITING_CONFIRMATION', 'PLANNED', 'EXPIRED'] as const) {
      expect(canOfferSelection(state, later, { state: 'SUBMITTED' }, now)).toBe(false);
    }
    for (const state of ['WITHDRAWN', 'SELECTED', 'NOT_SELECTED'] as const) {
      expect(canOfferSelection('PUBLISHED', later, { state }, now)).toBe(false);
    }
  });
});

describe('mission states of lot 08', () => {
  it('keeps a reservation and a planned mission out of the expired queue while the server has not expired them', () => {
    const awaiting = { state: 'AWAITING_CONFIRMATION', windowEnd: later } as const;
    expect(missionDisplayState(awaiting, now)).toBe('AWAITING_CONFIRMATION');
    expect(matchesMissionFilter(awaiting, 'ALL', now)).toBe(true);
    expect(matchesMissionFilter(awaiting, 'AWAITING_CONFIRMATION', now)).toBe(true);
    const plannedPastWindow = { state: 'PLANNED', windowEnd: earlier } as const;
    expect(missionDisplayState(plannedPastWindow, now)).toBe('PLANNED');
    expect(missionDisplayState({ state: 'EXPIRED', windowEnd: later }, now)).toBe('EXPIRED');
  });

  it('allows financial revisions until the technician confirms', () => {
    expect(isFinanciallyRevisable('PUBLISHED')).toBe(true);
    expect(isFinanciallyRevisable('AWAITING_CONFIRMATION')).toBe(true);
    expect(isFinanciallyRevisable('PLANNED')).toBe(false);
    expect(isFinanciallyRevisable('EXPIRED')).toBe(false);
  });
});

describe('candidate comparison', () => {
  it('matches declared skills ignoring case and accents, without inventing a score', () => {
    expect(matchingSkills(['réseau', 'Linux', 'Cisco'], ['Reseau', 'Windows Server'])).toEqual(['réseau']);
    expect(matchingSkills([], ['Réseau'])).toEqual([]);
  });

  it('names a candidate without a name explicitly', () => {
    expect(candidateName({ userId: 'u', firstName: ' Alice ', lastName: 'Martin', declaredSkills: [] })).toBe('Alice Martin');
    expect(candidateName({ userId: 'u', firstName: null, lastName: '  ', declaredSkills: [] })).toBe('Technicien sans nom renseigné');
  });
});

describe('confirmation deadline hint', () => {
  it('counts down for display only and defers to the server once reached', () => {
    expect(deadlineHint('2026-12-09T10:20:00.000Z', now)).toBe('Environ 20 min restantes');
    expect(deadlineHint('2026-12-10T10:00:00.000Z', now)).toBe('Environ 24 h restantes');
    expect(deadlineHint('2026-12-09T13:05:00.000Z', now)).toBe('Environ 3 h 05 restantes');
    expect(deadlineHint('2026-12-09T10:00:00.000Z', now)).toContain('actualisez');
  });
});

describe('command input validation', () => {
  it('bounds the confirmation delay to 1–72 whole hours', () => {
    expect(validateConfirmationHours('24')).toBeNull();
    expect(validateConfirmationHours(' 1 ')).toBeNull();
    expect(validateConfirmationHours('72')).toBeNull();
    for (const refused of ['0', '73', '', '1.5', '-1', 'abc', '100']) expect(validateConfirmationHours(refused)).not.toBeNull();
  });

  it('requires a bounded release reason without control characters', () => {
    expect(validateReleaseReason('Technicien indisponible\nArrêt maladie')).toBeNull();
    expect(validateReleaseReason('   ')).not.toBeNull();
    expect(validateReleaseReason('x'.repeat(2001))).not.toBeNull();
    expect(validateReleaseReason('motif\u0000caché')).not.toBeNull();
  });
});

describe('assignment failure messages', () => {
  it('explains concurrent selection, stale versions and changed terms by server code', () => {
    expect(assignmentFailureMessage({ kind: 'http', status: 412, code: 'ASSIGNMENT_VERSION_STALE' })).toContain('autre administrateur');
    expect(assignmentFailureMessage({ kind: 'http', status: 409, code: 'ASSIGNMENT_STATE_CONFLICT' })).toContain('déjà été réservée');
    expect(assignmentFailureMessage({ kind: 'http', status: 409, code: 'TECHNICIAN_NOT_ELIGIBLE' })).toContain('plus éligible');
    expect(assignmentFailureMessage({ kind: 'http', status: 409, code: 'ASSIGNMENT_TERMS_CHANGED' })).toContain('conditions financières');
  });

  it('never presents a network failure as a refusal and tells that a retry is safe', () => {
    const message = assignmentFailureMessage({ kind: 'network', status: 0, code: 'NETWORK' });
    expect(message).toContain('peut-être été enregistrée');
    expect(message).toContain('pas appliquée deux fois');
  });
});
