String formatMoney(String? value) {
  if (value == null || value.isEmpty) return 'Non renseignés';
  final parts = value.split('.');
  final integer = parts.first;
  final decimals = parts.length > 1 ? '${parts[1]}00'.substring(0, 2) : '00';

  final buffer = StringBuffer();
  for (var index = 0; index < integer.length; index++) {
    if (index > 0 && (integer.length - index) % 3 == 0) {
      buffer.write(' ');
    }
    buffer.write(integer[index]);
  }
  return '$buffer,$decimals €';
}

String formatDistance(num meters) {
  if (meters < 1000) return '${meters.round()} m';
  final kilometers = (meters / 1000).toStringAsFixed(1).replaceAll('.', ',');
  return '$kilometers km';
}

String formatFileSize(int bytes) {
  if (bytes < 1024) return '$bytes o';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).round()} Ko';
  final megabytes = (bytes / (1024 * 1024))
      .toStringAsFixed(1)
      .replaceAll('.', ',');
  return '$megabytes Mo';
}

const List<String> _months = [
  'janv.',
  'févr.',
  'mars',
  'avr.',
  'mai',
  'juin',
  'juil.',
  'août',
  'sept.',
  'oct.',
  'nov.',
  'déc.',
];

String formatDay(DateTime value) {
  final local = value.toLocal();
  return '${local.day} ${_months[local.month - 1]} ${local.year}';
}

String formatWindow(DateTime startsAt, DateTime endsAt) {
  final start = startsAt.toLocal();
  final end = endsAt.toLocal();
  final startTime = _time(start);
  final endTime = _time(end);
  if (_sameDay(start, end)) {
    return '${start.day} ${_months[start.month - 1]} · '
        '$startTime – $endTime';
  }
  return '${start.day} ${_months[start.month - 1]} $startTime – '
      '${end.day} ${_months[end.month - 1]} $endTime';
}

String accountStatusLabel(String status) {
  return switch (status) {
    'PENDING' => 'En attente de validation',
    'ACTIVE' => 'Actif',
    'SUSPENDED' => 'Suspendu',
    'REJECTED' => 'Refusé',
    _ => status,
  };
}

String _time(DateTime value) {
  final hours = value.hour.toString().padLeft(2, '0');
  final minutes = value.minute.toString().padLeft(2, '0');
  return '$hours:$minutes';
}

bool _sameDay(DateTime left, DateTime right) {
  return left.year == right.year &&
      left.month == right.month &&
      left.day == right.day;
}

/// « 10 déc. à 14:30 » (année ajoutée si elle diffère de [now]).
String formatDateTime(DateTime value, {DateTime? now}) {
  final local = value.toLocal();
  final reference = (now ?? DateTime.now()).toLocal();
  final year = local.year == reference.year ? '' : ' ${local.year}';
  return '${local.day} ${_months[local.month - 1]}$year à ${_time(local)}';
}

/// Temps restant avant une échéance, arrondi à la minute inférieure.
String formatRemaining(DateTime deadline, DateTime now) {
  final left = deadline.difference(now);
  if (left <= Duration.zero) return 'Délai dépassé';
  final days = left.inDays;
  final hours = left.inHours % 24;
  final minutes = left.inMinutes % 60;
  if (days > 0) return 'Il reste $days j $hours h';
  if (left.inHours > 0) {
    return 'Il reste $hours h ${minutes.toString().padLeft(2, '0')}';
  }
  if (minutes > 0) return 'Il reste $minutes min';
  return 'Moins d’une minute';
}
