import { ChangeDetectionStrategy, Component, inject } from '@angular/core';
import { FormControl, ReactiveFormsModule, Validators } from '@angular/forms';
import { MatButtonModule } from '@angular/material/button';
import { MAT_DIALOG_DATA, MatDialogModule, MatDialogRef } from '@angular/material/dialog';
import { MatFormFieldModule } from '@angular/material/form-field';
import { MatInputModule } from '@angular/material/input';

export interface AdmissionDecisionDialogData {
  readonly title: string;
  readonly message: string;
  readonly confirmLabel: string;
}

@Component({
  selector: 'wt-admission-decision-dialog',
  imports: [MatButtonModule, MatDialogModule, MatFormFieldModule, MatInputModule, ReactiveFormsModule],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <h2 mat-dialog-title>{{ data.title }}</h2>
    <mat-dialog-content>
      <p class="decision-message">{{ data.message }}</p>
      <mat-form-field appearance="outline" class="decision-reason">
        <mat-label>Motif</mat-label>
        <textarea matInput [formControl]="reason" rows="4" maxlength="1000" cdkFocusInitial></textarea>
        <mat-hint align="end">{{ reason.value.length }}/1000</mat-hint>
        @if (reason.hasError('required')) { <mat-error>Un motif est requis.</mat-error> }
        @if (reason.hasError('maxlength')) { <mat-error>Le motif ne peut pas dépasser 1000 caractères.</mat-error> }
      </mat-form-field>
    </mat-dialog-content>
    <mat-dialog-actions>
      <button matButton type="button" [mat-dialog-close]="null">Annuler</button>
      <button matButton="filled" type="button" [disabled]="reason.invalid" (click)="submit()">{{ data.confirmLabel }}</button>
    </mat-dialog-actions>
  `,
  styles: [`
    .decision-message { margin: 0 0 16px; color: var(--wt-secondary); line-height: 1.55; }
    .decision-reason { width: 100%; margin-top: 4px; }
  `],
})
export class AdmissionDecisionDialog {
  protected readonly data = inject<AdmissionDecisionDialogData>(MAT_DIALOG_DATA);
  private readonly dialogRef = inject(MatDialogRef<AdmissionDecisionDialog, string | null>);
  protected readonly reason = new FormControl('', {
    nonNullable: true,
    validators: [Validators.required, Validators.maxLength(1000)],
  });

  protected submit(): void {
    const reason = this.reason.value.trim();
    if (!reason) {
      this.reason.markAsTouched();
      return;
    }
    this.dialogRef.close(reason);
  }
}
