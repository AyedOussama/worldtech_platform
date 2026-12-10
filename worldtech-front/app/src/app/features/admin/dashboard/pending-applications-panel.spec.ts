import { provideHttpClient, withInterceptors } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';
import { provideZonelessChangeDetection } from '@angular/core';
import { TestBed, type ComponentFixture } from '@angular/core/testing';
import { provideRouter } from '@angular/router';
import { afterEach, beforeEach, describe, expect, it } from 'vitest';
import type { PendingApplicationPageView, PendingApplicationView } from '../../../api/generated/types.gen';
import { RUNTIME_CONFIG, parseRuntimeConfig } from '../../../core/config/runtime-config';
import { apiFailureInterceptor } from '../../../core/http/api-failure.interceptor';
import { PendingApplicationsPanel } from './pending-applications-panel';

// Preuves simulées (HttpTestingController) : elles ne remplacent pas la recette contre Spring Boot.
const base = '/api/web/v1';
const url = `${base}/admin/mission-applications/pending?size=50`;

function item(applicationId: string, firstName: string, minutesAgo: number): PendingApplicationView {
  return {
    applicationId, seenFinancialRevision: 1, createdAt: new Date(Date.now() - minutesAgo * 60_000).toISOString(),
    technician: { userId: `u-${applicationId}`, firstName, lastName: 'Martin', baseCity: 'Lyon', declaredSkills: ['Réseau'] },
    mission: {
      missionId: 'm-1', accountId: 'acc-1', siteId: 'site-1', title: 'Maintenance réseau', publicLabel: 'Lyon',
      windowStart: new Date(Date.now() + 86_400_000).toISOString(), windowEnd: new Date(Date.now() + 90_000_000).toISOString(),
      financialRevision: 1,
    },
  };
}

function page(items: PendingApplicationView[], total = items.length): PendingApplicationPageView {
  return { items, total, truncated: false };
}

describe('PendingApplicationsPanel', () => {
  let fixture: ComponentFixture<PendingApplicationsPanel>;
  let requests: HttpTestingController;
  let counts: number[];

  beforeEach(() => {
    TestBed.configureTestingModule({
      imports: [PendingApplicationsPanel],
      providers: [
        provideZonelessChangeDetection(),
        provideRouter([]),
        { provide: RUNTIME_CONFIG, useValue: parseRuntimeConfig({ appName: 'WorldTech', apiBaseUrl: base, googleLoginEnabled: false, telemetryEnabled: false, buildVersion: 'test' }) },
        provideHttpClient(withInterceptors([apiFailureInterceptor])),
        provideHttpClientTesting(),
      ],
    });
    requests = TestBed.inject(HttpTestingController);
    counts = [];
  });

  afterEach(() => {
    fixture.destroy();
    requests.verify();
  });

  async function render(first: PendingApplicationPageView): Promise<HTMLElement> {
    fixture = TestBed.createComponent(PendingApplicationsPanel);
    fixture.componentRef.setInput('places', new Map([['m-1', { accountName: 'Acme', siteName: 'Siège Lyon' }]]));
    fixture.componentInstance.countChange.subscribe((count) => counts.push(count));
    requests.expectOne(url).flush(first);
    await fixture.whenStable();
    return fixture.nativeElement as HTMLElement;
  }

  it('affiche les candidatures groupées par mission avec un lien direct vers l’affectation', async () => {
    const element = await render(page([item('a-1', 'Alice', 30), item('a-2', 'Bruno', 5)]));
    expect(element.textContent).toContain('Maintenance réseau');
    expect(element.textContent).toContain('Acme · Siège Lyon');
    expect(element.textContent).toContain('2 candidats');
    expect(element.textContent).toContain('Bruno Martin');
    expect(element.textContent).not.toContain('Nouvelle');
    const link = element.querySelector<HTMLAnchorElement>('a.pending-action');
    expect(link?.getAttribute('href')).toBe('/admin/missions?account=acc-1&site=site-1&mission=m-1');
    expect(counts).toEqual([2]);
  });

  it('signale une candidature arrivée depuis le chargement précédent', async () => {
    const element = await render(page([item('a-1', 'Alice', 30)]));
    fixture.componentInstance.refresh();
    requests.expectOne(url).flush(page([item('a-1', 'Alice', 30), item('a-2', 'Bruno', 0)]));
    await fixture.whenStable();
    expect(element.querySelectorAll('.pending-badge')).toHaveLength(1);
    expect(element.textContent).toContain('1 nouvelle candidature à examiner.');
    expect(counts).toEqual([1, 2]);
  });

  it('présente un état vide explicite', async () => {
    const element = await render(page([]));
    expect(element.textContent).toContain('Aucune candidature en attente');
  });

  it('conserve la dernière liste si un rafraîchissement échoue', async () => {
    const element = await render(page([item('a-1', 'Alice', 30)]));
    fixture.componentInstance.refresh();
    requests.expectOne(url).flush({}, { status: 503, statusText: 'Unavailable' });
    await fixture.whenStable();
    expect(element.textContent).toContain('Alice Martin');
    expect(element.querySelector('[role="alert"]')?.textContent).toContain('Impossible de charger les candidatures');
  });

  it('indique les candidatures non affichées au-delà de la page', async () => {
    const element = await render(page([item('a-1', 'Alice', 30)], 60));
    expect(element.textContent).toContain('59 autre(s) candidature(s)');
  });
});
