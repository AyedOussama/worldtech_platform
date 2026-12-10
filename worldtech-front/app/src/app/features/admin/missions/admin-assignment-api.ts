import { HttpClient, HttpParams } from '@angular/common/http';
import { Injectable, inject } from '@angular/core';
import type { Observable } from 'rxjs';
import type {
  AdminApplicationPageView,
  AdminAssignmentPageView,
  PendingApplicationPageView,
  AssignmentCommandView,
  ReleaseBody,
  SelectionBody,
} from '../../../api/generated/types.gen';
import { RUNTIME_CONFIG } from '../../../core/config/runtime-config';

/** Lot 08 côté ADMIN : lecture des candidatures, sélection (réservation) et libération. La confirmation reste au technicien (Flutter). */
@Injectable({ providedIn: 'root' })
export class AdminAssignmentApi {
  private readonly http = inject(HttpClient);
  private readonly base = inject(RUNTIME_CONFIG).apiBaseUrl;

  applications(accountId: string, siteId: string, missionId: string): Observable<AdminApplicationPageView> {
    return this.http.get<AdminApplicationPageView>(`${this.missionUrl(accountId, siteId, missionId)}/applications`, {
      ...this.headers(), params: new HttpParams().set('page', 0).set('size', 100),
    });
  }

  assignments(accountId: string, siteId: string, missionId: string): Observable<AdminAssignmentPageView> {
    return this.http.get<AdminAssignmentPageView>(`${this.missionUrl(accountId, siteId, missionId)}/assignments`, {
      ...this.headers(), params: new HttpParams().set('page', 0).set('size', 100),
    });
  }

  /** File transverse : candidatures sur des missions encore attribuables, les plus récentes d'abord (tableau de bord). */
  pending(size = 50): Observable<PendingApplicationPageView> {
    return this.http.get<PendingApplicationPageView>(`${this.base}/admin/mission-applications/pending`, {
      ...this.headers(), params: new HttpParams().set('size', size),
    });
  }

  /** `missionVersion` : version de la mission lue (If-Match) ; la réponse porte la nouvelle version de la mission. */
  select(accountId: string, siteId: string, missionId: string, applicationId: string, missionVersion: number,
    body: SelectionBody, idempotencyKey: string): Observable<AssignmentCommandView> {
    return this.http.post<AssignmentCommandView>(
      `${this.missionUrl(accountId, siteId, missionId)}/applications/${encodeURIComponent(applicationId)}/select`, body,
      this.headers({ 'If-Match': `"${missionVersion}"`, 'Idempotency-Key': idempotencyKey }));
  }

  release(accountId: string, siteId: string, missionId: string, assignmentId: string, missionVersion: number,
    body: ReleaseBody, idempotencyKey: string): Observable<AssignmentCommandView> {
    return this.http.post<AssignmentCommandView>(
      `${this.missionUrl(accountId, siteId, missionId)}/assignments/${encodeURIComponent(assignmentId)}/release`, body,
      this.headers({ 'If-Match': `"${missionVersion}"`, 'Idempotency-Key': idempotencyKey }));
  }

  private missionUrl(accountId: string, siteId: string, missionId: string): string {
    return `${this.base}/admin/client-accounts/${encodeURIComponent(accountId)}/sites/${encodeURIComponent(siteId)}`
      + `/missions/${encodeURIComponent(missionId)}`;
  }

  private headers(extra: Record<string, string> = {}): { headers: Record<string, string>; timeout: number } {
    return { headers: { Accept: 'application/json', ...extra }, timeout: 15_000 };
  }
}
