import type { AdminApplicationView, AdminAssignmentView, CandidateView } from '../../../api/generated/types.gen';
import type { ApiFailure } from '../../../core/http/api-failure';
import type { StatusTone } from '../../../shared/ui/status-label';
import type { MissionState } from './mission-status';

export type ApplicationState = AdminApplicationView['state'];
export type AssignmentState = AdminAssignmentView['state'];

/** Bornes arbitrées le 09/12/2026 ; le serveur reste seul juge (400 hors bornes). */
export const CONFIRMATION_HOURS = { min: 1, max: 72, default: 24 } as const;
export const RELEASE_REASON_MAX = 2000;

export function applicationStateLabel(state: ApplicationState): string {
  switch (state) {
    case 'SUBMITTED': return 'Candidature reçue';
    case 'WITHDRAWN': return 'Retirée';
    case 'SELECTED': return 'Sélectionnée';
    case 'NOT_SELECTED': return 'Non retenue';
  }
}

export function applicationStateTone(state: ApplicationState): StatusTone {
  return state === 'SUBMITTED' ? 'info' : state === 'SELECTED' ? 'success' : 'neutral';
}

export function assignmentStateLabel(state: AssignmentState): string {
  switch (state) {
    case 'RESERVED': return 'Réservée, confirmation attendue';
    case 'CONFIRMED': return 'Confirmée par le technicien';
    case 'DECLINED': return 'Refusée par le technicien';
    case 'EXPIRED': return 'Expirée sans réponse';
    case 'RELEASED': return 'Libérée par l’administration';
  }
}

export function assignmentStateTone(state: AssignmentState): StatusTone {
  switch (state) {
    case 'RESERVED': return 'warning';
    case 'CONFIRMED': return 'success';
    case 'DECLINED': case 'EXPIRED': return 'neutral';
    case 'RELEASED': return 'error';
  }
}

export function isActiveAssignment(assignment: Pick<AdminAssignmentView, 'state'>): boolean {
  return assignment.state === 'RESERVED' || assignment.state === 'CONFIRMED';
}

/**
 * Indique seulement si l'interface propose la sélection ; l'unicité de l'affectation
 * et l'état réel sont garantis par le serveur (verrou mission, index unique, If-Match).
 */
export function canOfferSelection(missionState: MissionState, windowStart: string, application: Pick<AdminApplicationView, 'state'>,
  now: number = Date.now()): boolean {
  return missionState === 'PUBLISHED' && application.state === 'SUBMITTED' && new Date(windowStart).getTime() > now;
}

export function candidateName(candidate: CandidateView): string {
  const name = [candidate.firstName?.trim(), candidate.lastName?.trim()].filter(Boolean).join(' ');
  return name || 'Technicien sans nom renseigné';
}

/** Compétences déclarées qui correspondent à la mission, sans tenir compte de la casse ni des accents. Aucun score n'est calculé. */
export function matchingSkills(declared: readonly string[], required: readonly string[]): readonly string[] {
  const wanted = new Set(required.map(normalizeSkill));
  return declared.filter((skill) => wanted.has(normalizeSkill(skill)));
}

function normalizeSkill(value: string): string {
  return value.normalize('NFD').replace(/[̀-ͯ]/g, '').trim().toLowerCase();
}

/**
 * Aide d'affichage de l'échéance. L'heure du serveur tranche : une échéance dépassée côté
 * navigateur n'est présentée comme expirée qu'après actualisation de l'état serveur.
 */
export function deadlineHint(expiresAt: string, now: number = Date.now()): string {
  const remaining = new Date(expiresAt).getTime() - now;
  if (remaining <= 0) return 'Échéance atteinte : actualisez pour voir le résultat enregistré par le serveur.';
  const minutes = Math.ceil(remaining / 60_000);
  if (minutes < 60) return `Environ ${minutes} min restantes`;
  const hours = Math.floor(minutes / 60);
  const rest = minutes % 60;
  return `Environ ${hours} h${rest > 0 ? ` ${String(rest).padStart(2, '0')}` : ''} restantes`;
}

export function validateConfirmationHours(raw: string): string | null {
  const value = raw.trim();
  if (!/^\d{1,2}$/.test(value)) return `Indiquez un nombre entier d’heures entre ${CONFIRMATION_HOURS.min} et ${CONFIRMATION_HOURS.max}.`;
  const hours = Number(value);
  return hours >= CONFIRMATION_HOURS.min && hours <= CONFIRMATION_HOURS.max ? null
    : `Indiquez un nombre entier d’heures entre ${CONFIRMATION_HOURS.min} et ${CONFIRMATION_HOURS.max}.`;
}

export function validateReleaseReason(raw: string): string | null {
  const value = raw.trim();
  if (!value) return 'Le motif de libération est obligatoire.';
  if (raw.length > RELEASE_REASON_MAX) return `Le motif est limité à ${RELEASE_REASON_MAX} caractères.`;
  // eslint-disable-next-line no-control-regex
  if (/[\u0000-\u0008\u000b-\u001f\u007f]/.test(raw)) return 'Le motif contient des caractères non autorisés.';
  return null;
}

function failureOf(error: unknown): Partial<ApiFailure> | null {
  return typeof error === 'object' && error !== null ? error as Partial<ApiFailure> : null;
}

/** Messages des commandes de sélection/libération, par code serveur puis par statut. */
export function assignmentFailureMessage(error: unknown): string {
  const failure = failureOf(error);
  switch (failure?.code) {
    case 'ASSIGNMENT_VERSION_STALE':
      return 'La mission a changé depuis votre lecture (autre administrateur, révision ou réponse du technicien). Rechargez avant de recommencer.';
    case 'ASSIGNMENT_STATE_CONFLICT':
      return 'La mission ou la candidature n’est plus dans un état qui permet cette action. Elle a peut-être déjà été réservée. Rechargez la mission.';
    case 'TECHNICIAN_NOT_ELIGIBLE':
      return 'Ce technicien n’est plus éligible (compte suspendu, non vérifié ou rôle modifié). Choisissez un autre candidat.';
    case 'ASSIGNMENT_TERMS_CHANGED':
      return 'Les conditions financières ont changé. Rechargez la mission pour voir la révision courante.';
    case 'ASSIGNMENT_EXPIRED':
      return 'La réservation est échue. Rechargez la mission pour voir son nouvel état.';
    case 'APPLICATION_NOT_FOUND': case 'ASSIGNMENT_NOT_FOUND': case 'MISSION_UNAVAILABLE':
      return 'Candidature, affectation ou mission introuvable pour cette session. Rechargez la mission.';
    case 'IDEMPOTENCY_CONFLICT':
      return 'Cette commande a déjà été envoyée avec d’autres valeurs. Rechargez la mission avant de recommencer.';
    default:
      break;
  }
  switch (failure?.status) {
    case 0: return 'Le service est injoignable. La commande a peut-être été enregistrée : réessayez, elle ne sera pas appliquée deux fois.';
    case 400: return 'Les informations envoyées ne sont pas acceptées. Vérifiez les champs et réessayez.';
    case 401: return 'La session a expiré. Reconnectez-vous avant de reprendre.';
    case 403: return 'Action refusée. La session ADMIN ou sa preuve MFA n’est plus valide.';
    case 404: return 'Candidature, affectation ou mission introuvable pour cette session.';
    case 409: return 'Cette action n’est pas possible dans l’état actuel de la mission. Rechargez-la.';
    case 412: return 'La mission a changé depuis sa lecture. Rechargez avant de recommencer.';
    case 429: return 'Trop de tentatives. Attendez avant de réessayer.';
    default: return 'Le service est temporairement indisponible. La commande a peut-être été enregistrée : réessayez, elle ne sera pas appliquée deux fois.';
  }
}
