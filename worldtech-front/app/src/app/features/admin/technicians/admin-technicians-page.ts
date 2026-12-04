import { DOCUMENT } from '@angular/common';
import { ChangeDetectionStrategy, Component, DestroyRef, computed, inject, signal } from '@angular/core';
import { takeUntilDestroyed } from '@angular/core/rxjs-interop';
import { MatButtonModule } from '@angular/material/button';
import { MatDialog } from '@angular/material/dialog';
import { LucideRefreshCw } from '@lucide/angular';
import { forkJoin } from 'rxjs';
import { finalize } from 'rxjs/operators';
import type { AdminAdmissionHistoryEvent, AdmissionSummary } from '../../../api/generated/types.gen';
import { EmptyState } from '../../../shared/ui/empty-state';
import { PageHeader } from '../../../shared/ui/page-header';
import { StatusLabel } from '../../../shared/ui/status-label';
import {
  PENDING_STATES,
  admissionActionLabel,
  admissionStateLabel,
  admissionStateTone,
  directoryFailureMessage,
  documentsLabel,
  dossierReference,
  fileSizeLabel,
  formatDateTime,
  radiusLabel,
  sortAdmissions,
  technicianDecisionFailureMessage,
  technicianDisplayName,
} from '../directory/admin-directory';
import { AdmissionDecisionDialog, type AdmissionDecisionDialogData } from '../directory/admission-decision-dialog';
import {
  AdminDirectoryApi,
  type TechnicianAdmissionDetail,
  type TechnicianDecision,
} from '../directory/admin-directory-api';

type TechnicianFilter = 'PENDING' | 'APPROVED';

const DECISION_CONFIG: Record<TechnicianDecision, AdmissionDecisionDialogData> = {
  approve: {
    title: 'Valider ce technicien',
    message: 'Le compte sera activé et pourra découvrir les missions correspondant à son rayon et à ses compétences. Téléchargez et relisez le CV PDF avant de confirmer.',
    confirmLabel: 'Valider le technicien',
  },
  'request-information': {
    title: 'Demander un complément',
    message: 'Le technicien recevra ce motif et pourra corriger son dossier avant une nouvelle soumission.',
    confirmLabel: 'Demander le complément',
  },
  reject: {
    title: 'Refuser ce dossier',
    message: 'Le dossier sera refusé. Indiquez un motif clair et factuel.',
    confirmLabel: 'Refuser le dossier',
  },
};

@Component({
  selector: 'wt-admin-technicians-page',
  imports: [MatButtonModule, PageHeader, EmptyState, StatusLabel, LucideRefreshCw],
  changeDetection: ChangeDetectionStrategy.OnPush,
  templateUrl: './admin-technicians-page.html',
})
export class AdminTechniciansPage {
  private readonly api = inject(AdminDirectoryApi);
  private readonly dialog = inject(MatDialog);
  private readonly destroyRef = inject(DestroyRef);
  private readonly document = inject(DOCUMENT);

  protected readonly filter = signal<TechnicianFilter>('PENDING');
  protected readonly pending = signal<readonly AdmissionSummary[]>([]);
  protected readonly approved = signal<readonly AdmissionSummary[]>([]);
  protected readonly selectedId = signal('');
  protected readonly detail = signal<TechnicianAdmissionDetail | null>(null);
  protected readonly history = signal<readonly AdminAdmissionHistoryEvent[]>([]);
  protected readonly loading = signal(false);
  protected readonly detailLoading = signal(false);
  protected readonly decisionBusy = signal(false);
  protected readonly downloadingCv = signal(false);
  protected readonly error = signal('');
  protected readonly decisionError = signal('');

  protected readonly formatDateTime = formatDateTime;
  protected readonly dossierReference = dossierReference;
  protected readonly stateLabel = admissionStateLabel;
  protected readonly stateTone = admissionStateTone;
  protected readonly actionLabel = admissionActionLabel;
  protected readonly technicianName = technicianDisplayName;
  protected readonly documentsLabel = documentsLabel;
  protected readonly formatFileSize = fileSizeLabel;
  protected readonly radiusLabel = radiusLabel;

  protected readonly list = computed(() => this.filter() === 'PENDING' ? this.pending() : this.approved());
  protected readonly counts = computed(() => ({ pending: this.pending().length, approved: this.approved().length }));

  constructor() {
    this.load();
  }

  protected reload(): void {
    this.clearSelection();
    this.load();
  }

  protected setFilter(filter: TechnicianFilter): void {
    this.filter.set(filter);
    const selected = this.selectedId();
    if (selected && !this.list().some((item) => item.dossierId === selected)) this.clearSelection();
  }

  protected select(item: AdmissionSummary): void {
    this.selectedId.set(item.dossierId);
    this.detail.set(null);
    this.history.set([]);
    this.error.set('');
    this.decisionError.set('');
    this.detailLoading.set(true);
    forkJoin({
      detail: this.api.technicianDetail(item.dossierId),
      history: this.api.technicianHistory(item.dossierId),
    }).pipe(
      finalize(() => this.detailLoading.set(false)),
      takeUntilDestroyed(this.destroyRef),
    ).subscribe({
      next: ({ detail, history }) => {
        this.detail.set(detail);
        this.history.set(history);
      },
      error: (error: unknown) => this.error.set(directoryFailureMessage(error)),
    });
  }

  protected downloadCv(): void {
    const current = this.detail();
    if (!current?.dossier.cv || this.downloadingCv()) return;
    this.error.set('');
    this.downloadingCv.set(true);
    this.api.downloadTechnicianCv(current.dossier.dossierId).pipe(
      finalize(() => this.downloadingCv.set(false)),
      takeUntilDestroyed(this.destroyRef),
    ).subscribe({
      next: (blob) => {
        const url = URL.createObjectURL(blob);
        const link = this.document.createElement('a');
        link.href = url;
        link.download = current.dossier.cv?.fileName ?? 'cv.pdf';
        link.click();
        URL.revokeObjectURL(url);
      },
      error: (error: unknown) => this.error.set(directoryFailureMessage(error)),
    });
  }

  protected decide(decision: TechnicianDecision): void {
    const current = this.detail();
    if (!current || current.dossier.state !== 'SUBMITTED' || this.decisionBusy()) return;
    this.decisionError.set('');
    this.dialog.open<AdmissionDecisionDialog, AdmissionDecisionDialogData, string | null>(AdmissionDecisionDialog, {
      data: DECISION_CONFIG[decision],
      width: '520px',
      maxWidth: '92vw',
      restoreFocus: true,
    }).afterClosed().pipe(
      takeUntilDestroyed(this.destroyRef),
    ).subscribe((reason) => {
      if (reason) this.submitDecision(current, decision, reason);
    });
  }

  private submitDecision(current: TechnicianAdmissionDetail, decision: TechnicianDecision, reason: string): void {
    this.decisionBusy.set(true);
    this.decisionError.set('');
    this.api.decideTechnician(current.dossier.dossierId, decision, reason, current.dossier.version).pipe(
      finalize(() => this.decisionBusy.set(false)),
      takeUntilDestroyed(this.destroyRef),
    ).subscribe({
      next: () => this.reload(),
      error: (error: unknown) => this.decisionError.set(technicianDecisionFailureMessage(error)),
    });
  }

  private load(): void {
    this.loading.set(true);
    this.error.set('');
    forkJoin({
      pending: forkJoin(PENDING_STATES.map((state) => this.api.technicians(state))),
      approved: this.api.technicians('APPROVED'),
    }).pipe(
      finalize(() => this.loading.set(false)),
      takeUntilDestroyed(this.destroyRef),
    ).subscribe({
      next: ({ pending, approved }) => {
        this.pending.set(sortAdmissions(pending.flat()));
        this.approved.set(sortAdmissions(approved));
      },
      error: (error: unknown) => this.error.set(directoryFailureMessage(error)),
    });
  }

  private clearSelection(): void {
    this.selectedId.set('');
    this.detail.set(null);
    this.history.set([]);
    this.decisionError.set('');
  }
}
