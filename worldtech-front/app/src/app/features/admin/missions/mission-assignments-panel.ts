import { ChangeDetectionStrategy, Component, DestroyRef, computed, inject, input, output, signal } from '@angular/core';
import { takeUntilDestroyed, toObservable } from '@angular/core/rxjs-interop';
import { FormControl, FormGroup, ReactiveFormsModule } from '@angular/forms';
import { MatButtonModule } from '@angular/material/button';
import { MatFormFieldModule } from '@angular/material/form-field';
import { MatInputModule } from '@angular/material/input';
import { catchError, forkJoin, interval, map, of, startWith, switchMap, tap } from 'rxjs';
import { finalize } from 'rxjs/operators';
import type {
  AdminApplicationView,
  AdminAssignmentView,
  MissionFinancialView,
  MissionSummaryView,
} from '../../../api/generated/types.gen';
import { MoneyDisplay } from '../../../shared/ui/money-display';
import { StatusLabel } from '../../../shared/ui/status-label';
import { AdminAssignmentApi } from './admin-assignment-api';
import {
  CONFIRMATION_HOURS,
  RELEASE_REASON_MAX,
  applicationStateLabel,
  applicationStateTone,
  assignmentFailureMessage,
  assignmentStateLabel,
  assignmentStateTone,
  canOfferSelection,
  candidateName,
  deadlineHint,
  isActiveAssignment,
  matchingSkills,
  validateConfirmationHours,
  validateReleaseReason,
} from './assignment-view';
import { isNetworkFailure } from './mission-feedback';
import { formatDateTime } from './mission-form';

interface PendingCommand { readonly target: string; readonly value: string; readonly key: string }

interface Lists { readonly applications: readonly AdminApplicationView[]; readonly assignments: readonly AdminAssignmentView[] }

@Component({
  selector: 'wt-mission-assignments-panel',
  imports: [ReactiveFormsModule, MatButtonModule, MatFormFieldModule, MatInputModule, MoneyDisplay, StatusLabel],
  changeDetection: ChangeDetectionStrategy.OnPush,
  templateUrl: './mission-assignments-panel.html',
})
export class MissionAssignmentsPanel {
  private readonly api = inject(AdminAssignmentApi);
  private readonly destroyRef = inject(DestroyRef);

  readonly accountId = input.required<string>();
  readonly siteId = input.required<string>();
  readonly mission = input.required<MissionSummaryView>();
  readonly financial = input<MissionFinancialView | null | undefined>(null);
  /** La mission a changé côté serveur : le parent affiche le message et relit son détail (donc sa version). */
  readonly changed = output<string>();

  protected readonly applications = signal<readonly AdminApplicationView[]>([]);
  protected readonly assignments = signal<readonly AdminAssignmentView[]>([]);
  protected readonly loading = signal(false);
  protected readonly busy = signal(false);
  protected readonly error = signal('');
  protected readonly fieldError = signal('');
  protected readonly selectingId = signal('');
  protected readonly releasing = signal(false);
  /** Horloge d'affichage seulement ; l'échéance réelle est tranchée par le serveur. */
  protected readonly now = signal(Date.now());

  protected readonly selectionForm = new FormGroup({ hours: new FormControl(String(CONFIRMATION_HOURS.default), { nonNullable: true }) });
  protected readonly releaseForm = new FormGroup({ reason: new FormControl('', { nonNullable: true }) });
  private readonly hoursControl = this.selectionForm.controls.hours;
  private readonly reasonControl = this.releaseForm.controls.reason;
  protected readonly hours = CONFIRMATION_HOURS;
  protected readonly reasonMax = RELEASE_REASON_MAX;

  protected readonly active = computed(() => this.assignments().find(isActiveAssignment) ?? null);
  protected readonly closed = computed(() => this.assignments().filter((item) => !isActiveAssignment(item)));
  protected readonly submitted = computed(() => this.applications().filter((item) => item.state === 'SUBMITTED').length);
  protected readonly revisedSinceSelection = computed(() => {
    const active = this.active();
    return active?.state === 'RESERVED' && this.mission().financialRevision > active.selectedFinancialRevision;
  });
  protected readonly selectionHint = computed(() => {
    const mission = this.mission();
    switch (mission.state) {
      case 'DRAFT': return 'Publiez la mission pour recevoir des candidatures.';
      case 'AWAITING_CONFIRMATION': return 'Une réservation est en cours : aucune autre sélection tant que le technicien n’a pas répondu ou que la réservation n’est pas libérée ou échue.';
      case 'PLANNED': return 'Mission planifiée : l’affectation est confirmée. Une nouvelle sélection exige d’abord sa libération motivée.';
      case 'EXPIRED': return 'Mission expirée : aucune sélection n’est possible.';
      case 'PUBLISHED':
        return new Date(mission.windowStart).getTime() > this.now() ? '' : 'Le créneau a commencé : la sélection n’est plus possible.';
    }
  });

  protected readonly formatDateTime = formatDateTime;
  protected readonly candidateName = candidateName;
  protected readonly applicationStateLabel = applicationStateLabel;
  protected readonly applicationStateTone = applicationStateTone;
  protected readonly assignmentStateLabel = assignmentStateLabel;
  protected readonly assignmentStateTone = assignmentStateTone;

  private loadedMission = '';
  private selectCommand: PendingCommand | null = null;
  private releaseCommand: PendingCommand | null = null;

  private readonly request = computed(() => ({
    accountId: this.accountId(), siteId: this.siteId(), missionId: this.mission().missionId, version: this.mission().version,
  }), { equal: (a, b) => a.accountId === b.accountId && a.siteId === b.siteId && a.missionId === b.missionId && a.version === b.version });

  constructor() {
    toObservable(this.request).pipe(
      tap((request) => {
        this.loading.set(true);
        if (request.missionId !== this.loadedMission) this.resetLocalState();
        this.loadedMission = request.missionId;
      }),
      switchMap((request) => forkJoin({
        applications: this.api.applications(request.accountId, request.siteId, request.missionId).pipe(map((page) => page.items)),
        assignments: this.api.assignments(request.accountId, request.siteId, request.missionId).pipe(map((page) => page.items)),
      }).pipe(
        catchError((error: unknown) => {
          this.error.set(assignmentFailureMessage(error));
          return of<Lists>({ applications: [], assignments: [] });
        }),
        finalize(() => this.loading.set(false)),
      )),
      takeUntilDestroyed(this.destroyRef),
    ).subscribe((lists) => {
      this.applications.set(lists.applications);
      this.assignments.set(lists.assignments);
    });
    interval(30_000).pipe(startWith(0), takeUntilDestroyed(this.destroyRef)).subscribe(() => this.now.set(Date.now()));
  }

  protected canSelect(application: AdminApplicationView): boolean {
    return canOfferSelection(this.mission().state, this.mission().windowStart, application, this.now());
  }

  protected matches(application: AdminApplicationView): readonly string[] {
    return matchingSkills(application.technician.declaredSkills, this.mission().skills);
  }

  protected isMatch(application: AdminApplicationView, skill: string): boolean {
    return this.matches(application).includes(skill);
  }

  protected deadline(assignment: AdminAssignmentView): string {
    return deadlineHint(assignment.expiresAt, this.now());
  }

  protected openSelection(applicationId: string): void {
    this.selectingId.set(applicationId);
    this.releasing.set(false);
    this.fieldError.set('');
    this.error.set('');
    this.hoursControl.setValue(String(CONFIRMATION_HOURS.default));
    setTimeout(() => (document.getElementById('selection-hours') as HTMLElement | null)?.focus());
  }

  protected cancelSelection(): void {
    this.selectingId.set('');
    this.fieldError.set('');
    this.selectCommand = null;
  }

  protected confirmSelection(application: AdminApplicationView): void {
    if (this.busy()) return;
    const raw = this.hoursControl.value;
    const issue = validateConfirmationHours(raw);
    this.fieldError.set(issue ?? '');
    if (issue) return;
    const hours = raw.trim();
    // Même cible et même délai après une coupure réseau : même clé, donc aucun second effet côté serveur.
    const pending = this.selectCommand;
    const key = pending && pending.target === application.applicationId && pending.value === hours ? pending.key : newIdempotencyKey();
    this.selectCommand = { target: application.applicationId, value: hours, key };
    const mission = this.mission();
    this.startCommand();
    this.api.select(this.accountId(), this.siteId(), mission.missionId, application.applicationId, mission.version,
      { confirmationHours: Number(hours) }, key).pipe(
      finalize(() => this.busy.set(false)),
      takeUntilDestroyed(this.destroyRef),
    ).subscribe({
      next: () => {
        this.selectCommand = null;
        this.selectingId.set('');
        this.changed.emit(`Mission réservée pour ${candidateName(application.technician)}. Elle n’est pas encore affectée : la confirmation du technicien est attendue depuis l’application mobile.`);
      },
      error: (error: unknown) => {
        this.error.set(assignmentFailureMessage(error));
        if (!isNetworkFailure(error)) this.selectCommand = null;
      },
    });
  }

  protected openRelease(): void {
    this.releasing.set(true);
    this.selectingId.set('');
    this.fieldError.set('');
    this.error.set('');
    setTimeout(() => (document.getElementById('release-reason') as HTMLElement | null)?.focus());
  }

  protected cancelRelease(): void {
    this.releasing.set(false);
    this.fieldError.set('');
    this.releaseCommand = null;
  }

  protected confirmRelease(assignment: AdminAssignmentView): void {
    if (this.busy()) return;
    const raw = this.reasonControl.value;
    const issue = validateReleaseReason(raw);
    this.fieldError.set(issue ?? '');
    if (issue) return;
    const reason = raw.trim();
    const pending = this.releaseCommand;
    const key = pending && pending.target === assignment.assignmentId && pending.value === reason ? pending.key : newIdempotencyKey();
    this.releaseCommand = { target: assignment.assignmentId, value: reason, key };
    const mission = this.mission();
    this.startCommand();
    this.api.release(this.accountId(), this.siteId(), mission.missionId, assignment.assignmentId, mission.version, { reason }, key).pipe(
      finalize(() => this.busy.set(false)),
      takeUntilDestroyed(this.destroyRef),
    ).subscribe({
      next: () => {
        this.releaseCommand = null;
        this.releasing.set(false);
        this.reasonControl.setValue('');
        this.changed.emit('Affectation libérée. La mission est remise en publication si son créneau n’a pas commencé, sinon elle est expirée.');
      },
      error: (error: unknown) => {
        this.error.set(assignmentFailureMessage(error));
        if (!isNetworkFailure(error)) this.releaseCommand = null;
      },
    });
  }

  protected reload(): void {
    this.changed.emit('');
  }

  private startCommand(): void {
    this.busy.set(true);
    this.error.set('');
  }

  private resetLocalState(): void {
    this.applications.set([]);
    this.assignments.set([]);
    this.error.set('');
    this.fieldError.set('');
    this.selectingId.set('');
    this.releasing.set(false);
    this.reasonControl.setValue('');
    this.selectCommand = null;
    this.releaseCommand = null;
  }
}

function newIdempotencyKey(): string {
  if (typeof crypto.randomUUID === 'function') return crypto.randomUUID();
  return [...crypto.getRandomValues(new Uint8Array(16))].map((value) => value.toString(16).padStart(2, '0')).join('');
}
