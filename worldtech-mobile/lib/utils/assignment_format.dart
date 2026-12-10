import '../data/mobile_models.dart';

String applicationStateLabel(ApplicationState state) {
  return switch (state) {
    ApplicationState.submitted => 'Candidature envoyée',
    ApplicationState.withdrawn => 'Candidature retirée',
    ApplicationState.selected => 'Retenue',
    ApplicationState.notSelected => 'Non retenue',
  };
}

String assignmentStateLabel(AssignmentState state) {
  return switch (state) {
    AssignmentState.reserved => 'À confirmer',
    AssignmentState.confirmed => 'Confirmée',
    AssignmentState.declined => 'Refusée',
    AssignmentState.expired => 'Délai dépassé',
    AssignmentState.released => 'Libérée par WorldTech',
  };
}

/// Message d'échec d'une commande (candidature, retrait, confirmation, refus).
/// Quand le résultat est inconnu, le technicien doit savoir qu'un nouvel essai
/// est sans risque.
String commandFailureMessage(Object error) {
  if (error is ApiException) {
    if (error.isNetwork) {
      return 'Connexion interrompue : votre demande a peut-être été '
          'enregistrée. Réessayez, elle ne sera pas appliquée deux fois.';
    }
    if ((error.statusCode ?? 0) >= 500) {
      return 'Le service est momentanément indisponible. Réessayez : votre '
          'demande ne sera pas appliquée deux fois.';
    }
    return error.message;
  }
  return 'L’opération n’a pas pu aboutir.';
}

/// Codes après lesquels la liste affichée est périmée et doit être rechargée.
bool shouldReloadAfter(Object error) {
  if (error is! ApiException) return false;
  return const {
    'ASSIGNMENT_TERMS_CHANGED',
    'ASSIGNMENT_EXPIRED',
    'ASSIGNMENT_STATE_CONFLICT',
    'MISSION_UNAVAILABLE',
    'APPLICATION_NOT_FOUND',
    'ASSIGNMENT_NOT_FOUND',
    'IDEMPOTENCY_CONFLICT',
  }.contains(error.code);
}
