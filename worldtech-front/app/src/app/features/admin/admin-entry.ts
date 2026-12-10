import { ChangeDetectionStrategy, Component, DestroyRef, computed, inject, signal, viewChild } from '@angular/core';
import { takeUntilDestroyed } from '@angular/core/rxjs-interop';
import { RouterLink } from '@angular/router';
import { MatButtonModule } from '@angular/material/button';
import {
  LucideArrowRight,
  LucideBriefcaseBusiness,
  LucideCalendarClock,
  LucideClipboardList,
  LucideHardHat,
  LucideRefreshCw,
  LucideShieldCheck,
  LucideUsersRound,
} from '@lucide/angular';
import { finalize } from 'rxjs/operators';
import { PageHeader } from '../../shared/ui/page-header';
import { StatusLabel } from '../../shared/ui/status-label';
import { AdminDashboardData, type DashboardSnapshot } from './dashboard/admin-dashboard-data';
import { PendingApplicationsPanel } from './dashboard/pending-applications-panel';
import { formatWindow } from './missions/mission-form';
import { missionStateLabel } from './missions/mission-status';

interface TaskItem {
  readonly label: string;
  readonly count: number;
  readonly path: string;
}

/** Tableau de bord ADMIN : chiffres réels issus des API existantes, aucune donnée fictive. */
@Component({
  selector: 'wt-admin-entry',
  imports: [
    PageHeader,
    StatusLabel,
    PendingApplicationsPanel,
    RouterLink,
    MatButtonModule,
    LucideArrowRight,
    LucideBriefcaseBusiness,
    LucideCalendarClock,
    LucideClipboardList,
    LucideHardHat,
    LucideRefreshCw,
    LucideShieldCheck,
    LucideUsersRound,
  ],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <wt-page-header title="Tableau de bord" description="Vue d’ensemble des missions, des techniciens et des comptes clients">
      <button matButton type="button" [disabled]="loading()" (click)="reload()">
        <svg lucideRefreshCw class="wt-icon" aria-hidden="true"></svg>
        Actualiser
      </button>
    </wt-page-header>

    @if (error()) {
      <p class="dashboard-error" role="alert">
        {{ error() }}
        <button matButton type="button" (click)="reload()">Réessayer</button>
      </p>
    }

    <section class="metrics" aria-label="Indicateurs" [attr.aria-busy]="loading()">
      <a class="metric" routerLink="/admin/missions">
        <span class="metric-head">
          <span class="metric-label">Missions à publier</span>
          <span class="metric-icon" data-tone="warning"><svg lucideBriefcaseBusiness class="wt-icon" aria-hidden="true"></svg></span>
        </span>
        <span class="metric-value tabular" [class.attention]="(data()?.missions?.draft ?? 0) > 0">{{ value(data()?.missions?.draft) }}</span>
        <span class="metric-detail">Brouillons encore publiables</span>
      </a>
      <a class="metric" routerLink="/admin/missions">
        <span class="metric-head">
          <span class="metric-label">Missions actives</span>
          <span class="metric-icon" data-tone="success"><svg lucideCalendarClock class="wt-icon" aria-hidden="true"></svg></span>
        </span>
        <span class="metric-value tabular">{{ value(data()?.missions?.published) }}</span>
        <span class="metric-detail">{{ expiredDetail() }}</span>
      </a>
      <a class="metric" routerLink="/admin/techniciens">
        <span class="metric-head">
          <span class="metric-label">Techniciens en attente</span>
          <span class="metric-icon"><svg lucideHardHat class="wt-icon" aria-hidden="true"></svg></span>
        </span>
        <span class="metric-value tabular" [class.attention]="(data()?.technicians?.pending ?? 0) > 0">{{ value(data()?.technicians?.pending) }}</span>
        <span class="metric-detail">{{ plural(data()?.technicians?.approved, 'technicien validé', 'techniciens validés') }}</span>
      </a>
      <a class="metric" routerLink="/admin/clients">
        <span class="metric-head">
          <span class="metric-label">Demandes clients</span>
          <span class="metric-icon"><svg lucideUsersRound class="wt-icon" aria-hidden="true"></svg></span>
        </span>
        <span class="metric-value tabular" [class.attention]="(data()?.clients?.pending ?? 0) > 0">{{ value(data()?.clients?.pending) }}</span>
        <span class="metric-detail">{{ plural(data()?.clients?.accounts, 'compte client validé', 'comptes clients validés') }}</span>
      </a>
    </section>

    <wt-pending-applications [places]="places()" (countChange)="pendingApplications.set($event)" />

    <div class="dashboard-grid">
      <section class="panel dashboard-panel" aria-labelledby="upcoming-title">
        <header class="panel-head">
          <h2 id="upcoming-title">Prochaines missions publiées</h2>
          <a class="panel-link" routerLink="/admin/missions">Toutes les missions<svg lucideArrowRight class="wt-icon" aria-hidden="true"></svg></a>
        </header>
        @if (loading() && !data()) {
          <p class="panel-empty" role="status">Chargement…</p>
        } @else if (upcoming().length === 0) {
          <div class="panel-empty">
            <p>Aucune mission publiée à venir.</p>
            <a matButton routerLink="/admin/missions">Préparer une mission</a>
          </div>
        } @else {
          <ul class="upcoming-list">
            @for (item of upcoming(); track item.mission.missionId) {
              <li class="upcoming-row">
                <span class="upcoming-copy">
                  <strong>{{ item.mission.title }}</strong>
                  <span>{{ item.accountName }} · {{ item.siteName }}</span>
                </span>
                <span class="upcoming-meta">
                  <span class="upcoming-window tabular">{{ formatWindow(item.mission.windowStart, item.mission.windowEnd) }}</span>
                  <wt-status-label [label]="stateLabel(item.mission.state)" [tone]="item.mission.state === 'AWAITING_CONFIRMATION' ? 'warning' : 'success'" />
                </span>
              </li>
            }
          </ul>
        }
      </section>

      <div class="side-column">
        <section class="panel dashboard-panel" aria-labelledby="tasks-title">
          <header class="panel-head">
            <h2 id="tasks-title"><svg lucideClipboardList class="wt-icon" aria-hidden="true"></svg>À traiter</h2>
          </header>
          @if (loading() && !data()) {
            <p class="panel-empty" role="status">Chargement…</p>
          } @else if (tasks().length === 0) {
            <p class="panel-empty">Rien à traiter pour le moment.</p>
          } @else {
            <ul class="task-list">
              @for (task of tasks(); track task.label) {
                <li>
                  <a class="task-row" [routerLink]="task.path">
                    <span>{{ task.label }}</span>
                    <span class="task-count tabular">{{ task.count }}</span>
                  </a>
                </li>
              }
            </ul>
          }
        </section>

        <a class="panel security-card" routerLink="/auth/securite">
          <span class="metric-icon"><svg lucideShieldCheck class="wt-icon" aria-hidden="true"></svg></span>
          <span class="security-copy">
            <strong>Sécurité du compte</strong>
            <span>Double authentification et codes de récupération. Les actions sensibles demandent une preuve MFA récente.</span>
          </span>
          <svg lucideArrowRight class="wt-icon security-arrow" aria-hidden="true"></svg>
        </a>
      </div>
    </div>
  `,
})
export class AdminEntry {
  private readonly source = inject(AdminDashboardData);
  private readonly destroyRef = inject(DestroyRef);

  protected readonly data = signal<DashboardSnapshot | null>(null);
  protected readonly loading = signal(false);
  protected readonly error = signal('');
  /** Candidatures en attente, comptées par le panneau qui se rafraîchit seul. */
  protected readonly pendingApplications = signal(0);
  private readonly pendingPanel = viewChild(PendingApplicationsPanel);
  protected readonly places = computed(() => this.data()?.places ?? new Map());
  protected readonly formatWindow = formatWindow;
  protected readonly stateLabel = missionStateLabel;

  protected readonly upcoming = computed(() => this.data()?.missions.upcoming ?? []);
  protected readonly expiredDetail = computed(() => {
    const expired = this.data()?.missions.expired;
    if (expired === undefined) return 'Publiées, réservées ou planifiées';
    return expired === 0 ? 'Aucune mission expirée' : this.plural(expired, 'mission expirée', 'missions expirées');
  });
  protected readonly tasks = computed<readonly TaskItem[]>(() => {
    const snapshot = this.data();
    if (!snapshot) return [];
    return [
      { label: 'Candidatures de techniciens à affecter', count: this.pendingApplications(), path: '/admin/missions' },
      { label: 'Dossiers techniciens à examiner', count: snapshot.technicians.pending, path: '/admin/techniciens' },
      { label: 'Demandes d’inscription client', count: snapshot.clients.pending, path: '/admin/clients' },
      { label: 'Brouillons de mission à publier', count: snapshot.missions.draft, path: '/admin/missions' },
      { label: 'Réservations en attente de confirmation', count: snapshot.missions.awaiting, path: '/admin/missions' },
    ].filter((task) => task.count > 0);
  });

  constructor() {
    this.reload();
  }

  protected reload(): void {
    this.pendingPanel()?.refresh();
    this.loading.set(true);
    this.error.set('');
    this.source.load().pipe(
      finalize(() => this.loading.set(false)),
      takeUntilDestroyed(this.destroyRef),
    ).subscribe({
      next: (snapshot) => this.data.set(snapshot),
      error: () => this.error.set('Impossible de charger le tableau de bord. Vérifiez la connexion au serveur.'),
    });
  }

  protected value(count: number | undefined): string {
    return count === undefined ? '—' : String(count);
  }

  protected plural(count: number | undefined, singular: string, plural: string): string {
    if (count === undefined) return ' ';
    return `${count} ${count > 1 ? plural : singular}`;
  }
}
