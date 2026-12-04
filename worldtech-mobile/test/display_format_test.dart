import 'package:flutter_test/flutter_test.dart';

import 'package:worldtech/utils/display_format.dart';

void main() {
  test('formats decimal money without losing the exact amount', () {
    expect(formatMoney('230.00'), '230,00 €');
    expect(formatMoney('25.5'), '25,50 €');
    expect(formatMoney('1234567.89'), '1 234 567,89 €');
    expect(formatMoney(null), 'Non renseignés');
    expect(formatMoney(''), 'Non renseignés');
  });

  test('formats distance in meters and kilometers', () {
    expect(formatDistance(950), '950 m');
    expect(formatDistance(1000), '1,0 km');
    expect(formatDistance(2450), '2,5 km');
  });

  test('formats a PDF size in French units', () {
    expect(formatFileSize(512), '512 o');
    expect(formatFileSize(2048), '2 Ko');
    expect(formatFileSize(5 * 1024 * 1024), '5,0 Mo');
  });

  test('formats a same-day mission window in French', () {
    final start = DateTime(2026, 11, 23, 9);
    final end = DateTime(2026, 11, 23, 12, 30);

    expect(formatWindow(start, end), '23 nov. · 09:00 – 12:30');
  });

  test('formats a cross-day mission window in French', () {
    final start = DateTime(2026, 12, 31, 22);
    final end = DateTime(2027, 1, 1, 2);

    expect(formatWindow(start, end), '31 déc. 22:00 – 1 janv. 02:00');
  });

  test('maps backend account statuses to French labels', () {
    expect(accountStatusLabel('PENDING'), 'En attente de validation');
    expect(accountStatusLabel('ACTIVE'), 'Actif');
    expect(accountStatusLabel('SUSPENDED'), 'Suspendu');
    expect(accountStatusLabel('REJECTED'), 'Refusé');
    expect(accountStatusLabel('UNKNOWN'), 'UNKNOWN');
  });
}
