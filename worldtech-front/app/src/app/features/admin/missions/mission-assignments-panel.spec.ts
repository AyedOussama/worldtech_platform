import { provideHttpClient, withInterceptors } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting, type TestRequest } from '@angular/common/http/testing';
import { provideZonelessChangeDetection } from '@angular/core';
import { TestBed, type ComponentFixture } from '@angular/core/testing';
import { afterEach, beforeEach, describe, expect, it } from 'vitest';
import type { AdminApplicationView, AdminAssignmentView, MissionSummaryView } from '../../../api/generated/types.gen';
import { RUNTIME_CONFIG, parseRuntimeConfig } from '../../../core/config/runtime-config';
import { apiFailureInterceptor } from '../../../core/http/api-failure.interceptor';
import { MissionAssignmentsPanel } from './mission-assignments-panel';

// Preuves simulées (HttpTestingController) : elles ne remplacent pas la recette contre Spring Boot.
const base = '/api/web/v1';
const accountId = '8bbb9301-a0b6-4b99-b0fd-7eb5804fa4c3';
const siteId = 'd421d526-4e9c-47d1-9048-aca8777882f0';
const missionId = '5e2f07b9-6fea-430b-b57c-b63fc74c8b19';
const applicationId = '0c6d1c55-7d5b-4f0f-9b8e-3d2b8e1c9a10';
const root = `${base}/admin/client-accounts/${accountId}/sites/${siteId}/missions/${missionId}`;

function mission(overrides: Partial<MissionSummaryView> = {}): MissionSummaryView {
  return {
    missionId, siteId, title: 'Maintenance réseau', publicSummary: 'Intervention.', skills: ['Réseau', 'Windows Server'],
    windowStart: new Date(Date.now() + 3 * 86_400_000).toISOString(), windowEnd: new Date(Date.now() + 3 * 86_400_000 + 3_600_000).toISOString(),
    publicLatitude: '48.856600', publicLongitude: '2.352200', state: 'PUBLISHED', financialRevision: 1, version: 4,
    createdAt: '2026-12-01T10:00:00Z', ...overrides,
  };
}

const application: AdminApplicationView = {
  applicationId, state: 'SUBMITTED', seenFinancialRevision: 1, version: 0, createdAt: '2026-12-08T10:00:00Z', updatedAt: '2026-12-08T10:00:00Z',
  technician: { userId: 'u-1', firstName: 'Alice', lastName: 'Martin', baseCity: 'Lyon', declaredSkills: ['réseau', 'Linux'] },
};

const reserved: AdminAssignmentView = {
  assignmentId: 'a-1', applicationId, technician: application.technician, state: 'RESERVED', selectedFinancialRevision: 0,
  reservedAt: '2026-12-08T11:00:00Z', expiresAt: new Date(Date.now() + 5 * 3_600_000).toISOString(), version: 0,
};

describe('MissionAssignmentsPanel', () => {
  let fixture: ComponentFixture<MissionAssignmentsPanel>;
  let requests: HttpTestingController;
  let emitted: string[];

  beforeEach(() => {
    TestBed.configureTestingModule({
      imports: [MissionAssignmentsPanel],
      providers: [
        provideZonelessChangeDetection(),
        { provide: RUNTIME_CONFIG, useValue: parseRuntimeConfig({ appName: 'WorldTech', apiBaseUrl: base, googleLoginEnabled: false, telemetryEnabled: false, buildVersion: 'test' }) },
        provideHttpClient(withInterceptors([apiFailureInterceptor])),
        provideHttpClientTesting(),
      ],
    });
    requests = TestBed.inject(HttpTestingController);
    emitted = [];
  });

  afterEach(() => requests.verify());

  async function render(current: MissionSummaryView, assignments: AdminAssignmentView[] = []): Promise<HTMLElement> {
    fixture = TestBed.createComponent(MissionAssignmentsPanel);
    fixture.componentRef.setInput('accountId', accountId);
    fixture.componentRef.setInput('siteId', siteId);
    fixture.componentRef.setInput('mission', current);
    fixture.componentRef.setInput('financial', { number: 1, remuneration: '180.00', expenses: null, createdAt: '2026-12-08T09:00:00Z' });
    fixture.componentInstance.changed.subscribe((message) => emitted.push(message));
    await fixture.whenStable();
    requests.expectOne(`${root}/applications?page=0&size=100`).flush({ items: [application], total: 1, page: 0, size: 100 });
    requests.expectOne(`${root}/assignments?page=0&size=100`).flush({ items: assignments, total: assignments.length, page: 0, size: 100 });
    await fixture.whenStable();
    return fixture.nativeElement as HTMLElement;
  }

  function button(element: HTMLElement, label: string): HTMLButtonElement {
    const found = [...element.querySelectorAll('button')].find((item) => item.textContent?.includes(label));
    if (!found) throw new Error(`Bouton absent : ${label}`);
    return found;
  }

  function selection(): TestRequest {
    return requests.expectOne(`${root}/applications/${applicationId}/select`);
  }

  it('compares the candidate on real data and explains that a selection is only a reservation', async () => {
    const element = await render(mission());
    expect(element.textContent).toContain('Alice Martin');
    expect(element.textContent).toContain('1/2 compétences demandées');
    button(element, 'Sélectionner').click();
    await fixture.whenStable();
    expect(element.textContent).toContain('Ce n’est pas encore une affectation');
    expect(element.textContent).toContain('Révision concernée');
  });

  it('sends the read mission version and reuses the same key after a network failure, so a retry cannot reserve twice', async () => {
    const element = await render(mission());
    button(element, 'Sélectionner').click();
    await fixture.whenStable();
    button(element, 'Réserver pour ce technicien').click();
    const first = selection();
    expect(first.request.headers.get('If-Match')).toBe('"4"');
    expect(first.request.body).toEqual({ confirmationHours: 24 });
    const key = first.request.headers.get('Idempotency-Key');
    expect(key).toBeTruthy();
    // Double clic pendant la commande : aucune seconde requête.
    await fixture.whenStable();
    button(element, 'Réserver pour ce technicien').click();
    requests.expectNone(`${root}/applications/${applicationId}/select`);

    first.error(new ProgressEvent('timeout'));
    await fixture.whenStable();
    expect(element.textContent).toContain('peut-être été enregistrée');
    expect(emitted).toEqual([]);

    button(element, 'Réserver pour ce technicien').click();
    const retry = selection();
    expect(retry.request.headers.get('Idempotency-Key')).toBe(key);
    retry.flush({ resourceId: 'a-1', version: 5, state: 'RESERVED' });
    await fixture.whenStable();
    expect(emitted).toHaveLength(1);
    expect(emitted[0]).toContain('confirmation du technicien est attendue');
  });

  it('shows a concurrent selection as a conflict and uses a new key for the next attempt', async () => {
    const element = await render(mission());
    button(element, 'Sélectionner').click();
    await fixture.whenStable();
    button(element, 'Réserver pour ce technicien').click();
    const first = selection();
    const key = first.request.headers.get('Idempotency-Key');
    first.flush({ status: 412, code: 'ASSIGNMENT_VERSION_STALE', traceId: '00000000-0000-4000-8000-000000000001' }, { status: 412, statusText: 'Precondition Failed' });
    await fixture.whenStable();
    expect(element.querySelector('[role=alert]')?.textContent).toContain('autre administrateur');
    expect(emitted).toEqual([]);

    button(element, 'Réserver pour ce technicien').click();
    const next = selection();
    expect(next.request.headers.get('Idempotency-Key')).not.toBe(key);
    next.flush({ status: 409, code: 'ASSIGNMENT_STATE_CONFLICT', traceId: '00000000-0000-4000-8000-000000000002' }, { status: 409, statusText: 'Conflict' });
    await fixture.whenStable();
    expect(element.querySelector('[role=alert]')?.textContent).toContain('déjà été réservée');
  });

  it('refuses an out-of-range delay locally without calling the server', async () => {
    const element = await render(mission());
    button(element, 'Sélectionner').click();
    await fixture.whenStable();
    const input = element.querySelector<HTMLInputElement>('#selection-hours');
    if (!input) throw new Error('Champ absent');
    input.value = '73';
    input.dispatchEvent(new Event('input'));
    button(element, 'Réserver pour ce technicien').click();
    await fixture.whenStable();
    requests.expectNone(`${root}/applications/${applicationId}/select`);
    expect(element.textContent).toContain('entre 1 et 72');
  });

  it('follows a reservation, warns about a later revision and never offers to confirm in place of the technician', async () => {
    const element = await render(mission({ state: 'AWAITING_CONFIRMATION' }), [reserved]);
    expect(element.textContent).toContain('Réservée, confirmation attendue');
    expect(element.textContent).toContain('restantes');
    expect(element.textContent).toContain('Le technicien devra confirmer la révision courante');
    expect([...element.querySelectorAll('button')].map((item) => item.textContent?.trim())).not.toContain('Confirmer');
    expect(element.textContent).not.toContain('Sélectionner…');
  });

  it('requires a reason before releasing and sends it with the mission version', async () => {
    const element = await render(mission({ state: 'AWAITING_CONFIRMATION', version: 7 }), [reserved]);
    button(element, 'Libérer').click();
    await fixture.whenStable();
    button(element, 'Confirmer la libération').click();
    await fixture.whenStable();
    requests.expectNone(`${root}/assignments/a-1/release`);
    expect(element.textContent).toContain('motif de libération est obligatoire');

    const reason = element.querySelector<HTMLTextAreaElement>('#release-reason');
    if (!reason) throw new Error('Champ absent');
    reason.value = '  Technicien indisponible  ';
    reason.dispatchEvent(new Event('input'));
    button(element, 'Confirmer la libération').click();
    const release = requests.expectOne(`${root}/assignments/a-1/release`);
    expect(release.request.headers.get('If-Match')).toBe('"7"');
    expect(release.request.body).toEqual({ reason: 'Technicien indisponible' });
    release.flush({ resourceId: 'a-1', version: 8, state: 'RELEASED' });
    await fixture.whenStable();
    expect(emitted[0]).toContain('Affectation libérée');
  });
});
