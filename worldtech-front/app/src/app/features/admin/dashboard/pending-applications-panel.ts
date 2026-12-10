import { ChangeDetectionStrategy, Component, DestroyRef, computed, inject, input, output, signal } from '@angular/core';
import { takeUntilDestroyed } from '@angular/core/rxjs-interop';
import { RouterLink } from '@angular/router';
import { MatButtonModule } from '@angular/material/button';
import { LucideArrowRight, LucideInbox, LucideRefreshCw } from '@lucide/angular';
import { Subscription, timer } from 'rxjs';
import { finalize } from 'rxjs/operators';
import type { PendingApplicationPageView } from '../../../api/generated/types.gen';
import { AdminAssignmentApi } from '../missions/admin-assignment-api';
import { formatWindow } from '../missions/mission-form';
import { candidatesSummary, groupPendingByMission, receivedLabel, type MissionPlace } from './pending-applications';

/** Rafraîchissement automatique : une nouvelle candidature apparaît sans recharger la page. */
export const PENDING_POLL_MS = 30_000;
export const PENDING_PAGE_SIZE = 50;
/** Durée du badge « Nouvelle » après l'arrivée d'une candidature. */
export const FRESH_MS = 10 * 60_000;

/**
 * File des candidatures en attente de décision, regroupées par mission.
 * Chaque groupe mène directement au panneau d'affectation de la mission.
 */
@Component({
  selector: 'wt-pending-applications',
  imports: [RouterLink, MatButtonModule, LucideArrowRight, LucideInbox, LucideRefreshCw],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <section class="panel dashboard-panel pending-panel" aria-labelledby="pending-title" [attr.aria-busy]="loading()">
      <header class="panel-head">
        <h2 id="pending-title">
          <svg lucideInbox class="wt-icon" aria-hidden="true"></svg>
          Candidatures à examiner
          @if (page(); as current) { <span class="task-count tabular">{{ current.total }}</span> }
        </h2>
        <span class="pending-refresh">
          @if (updatedAt(); as at) { <span class="pending-updated">Mis à jour à {{ at }}</span> }
          <button matButton type="button" [disabled]="loading()" (click)="refresh()" aria-label="Actualiser les candidatures">
            <svg lucideRefreshCw class="wt-icon" aria-hidden="true"></svg>
          </button>
        </span>
      </header>

      <p class="visually-hidden" aria-live="polite">{{ announcement() }}</p>

      @if (error() && !page()) {
        <p class="panel-empty" role="alert">{{ error() }}</p>
      } @else if (!page()) {
        <p class="panel-empty" role="status">Chargement…</p>
      } @else if (groups().length === 0) {
        <p class="panel-empty">Aucune candidature en attente. Les nouvelles candidatures des techniciens apparaîtront ici automatiquement.</p>
      } @else {
        @if (error()) { <p class="pending-warning" role="alert">{{ error() }}</p> }
        <ul class="pending-list">
          @for (group of groups(); track group.missionId) {
            <li class="pending-group" [class.fresh]="group.fresh">
              <div class="pending-mission">
                <span class="pending-copy">
                  <strong>{{ group.title }}</strong>
                  <span>{{ group.place }}</span>
                  <span class="tabular">{{ formatWindow(group.windowStart, group.windowEnd) }}</span>
                </span>
                <a matButton="filled" class="pending-action" routerLink="/admin/missions"
                  [queryParams]="{ account: group.accountId, site: group.siteId, mission: group.missionId }"
                  [attr.aria-label]="'Examiner et affecter : ' + group.title">
                  Examiner et affecter
                  <svg lucideArrowRight class="wt-icon" aria-hidden="true"></svg>
                </a>
              </div>
              <p class="pending-count">{{ summary(group.candidates.length) }}</p>
              <ul class="pending-candidates">
                @for (candidate of group.candidates; track candidate.applicationId) {
                  <li>
                    <span class="pending-name">{{ candidate.name }}@if (candidate.city) { <span> · {{ candidate.city }}</span> }</span>
                    <span class="pending-meta">
                      @if (candidate.fresh) { <span class="pending-badge">Nouvelle</span> }
                      <span class="tabular">{{ received(candidate.createdAt) }}</span>
                    </span>
                  </li>
                }
              </ul>
            </li>
          }
        </ul>
        @if (hidden() > 0) {
          <p class="pending-more">{{ hidden() }} autre(s) candidature(s) non affichée(s) : traitez les plus récentes ou ouvrez la page Missions.</p>
        }
      }
    </section>
  `,
})
export class PendingApplicationsPanel {
  private readonly api = inject(AdminAssignmentApi);
  private readonly destroyRef = inject(DestroyRef);

  /** Compte et site de chaque mission, fournis par le tableau de bord. */
  readonly places = input<ReadonlyMap<string, MissionPlace>>(new Map());
  /** Nombre de candidatures en attente, pour la liste « À traiter ». */
  readonly countChange = output<number>();

  protected readonly page = signal<PendingApplicationPageView | null>(null);
  protected readonly loading = signal(false);
  protected readonly error = signal('');
  protected readonly updatedAt = signal('');
  protected readonly announcement = signal('');
  /** Premier affichage de chaque candidature (0 : déjà là à l'ouverture du tableau de bord). */
  private readonly firstSeen = signal<ReadonlyMap<string, number>>(new Map());
  private readonly now = signal(Date.now());

  protected readonly formatWindow = formatWindow;
  protected readonly summary = candidatesSummary;
  protected readonly groups = computed(() =>
    groupPendingByMission(this.page()?.items ?? [], this.places(), (id) => {
      const seen = this.firstSeen().get(id) ?? 0;
      return seen > 0 && this.now() - seen < FRESH_MS;
    }));
  protected readonly hidden = computed(() => {
    const page = this.page();
    return page ? Math.max(0, page.total - page.items.length) : 0;
  });

  private request: Subscription | null = null;

  constructor() {
    this.refresh();
    timer(PENDING_POLL_MS, PENDING_POLL_MS).pipe(takeUntilDestroyed()).subscribe(() => this.refresh());
    const onVisible = (): void => { if (document.visibilityState === 'visible') this.refresh(); };
    document.addEventListener('visibilitychange', onVisible);
    this.destroyRef.onDestroy(() => {
      document.removeEventListener('visibilitychange', onVisible);
      this.request?.unsubscribe();
    });
  }

  refresh(): void {
    if (this.loading() || document.visibilityState === 'hidden') return;
    this.loading.set(true);
    this.request = this.api.pending(PENDING_PAGE_SIZE).pipe(
      finalize(() => this.loading.set(false)),
    ).subscribe({
      next: (page) => this.accept(page),
      error: () => this.error.set('Impossible de charger les candidatures. Nouvelle tentative automatique dans 30 secondes.'),
    });
  }

  protected received(createdAt: string): string {
    return receivedLabel(createdAt, this.now());
  }

  private accept(page: PendingApplicationPageView): void {
    const at = Date.now();
    const initial = this.page() === null;
    const previous = this.firstSeen();
    const firstSeen = new Map(page.items.map((item) => [item.applicationId, previous.get(item.applicationId) ?? (initial ? 0 : at)]));
    const arrivals = initial ? 0 : page.items.filter((item) => !previous.has(item.applicationId)).length;
    this.firstSeen.set(firstSeen);
    this.page.set(page);
    this.error.set('');
    this.now.set(at);
    this.updatedAt.set(new Intl.DateTimeFormat('fr-FR', { hour: '2-digit', minute: '2-digit' }).format(new Date()));
    this.announcement.set(arrivals > 0 ? `${arrivals > 1 ? `${arrivals} nouvelles candidatures` : '1 nouvelle candidature'} à examiner.` : '');
    this.countChange.emit(page.total);
  }
}
