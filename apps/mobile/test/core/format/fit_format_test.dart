import 'package:fitos/core/format/fit_format.dart';
import 'package:flutter_test/flutter_test.dart';

/// Beta 6.7.1 (UI rules): one date, duration and number style everywhere.
void main() {
  final now = DateTime(2026, 12, 1);

  test('a date is "Mon 9 Nov", with the year only outside this year', () {
    expect(FitFormat.date(DateTime(2026, 11, 9), now: now), 'Mon 9 Nov');
    expect(FitFormat.date(DateTime(2025, 11, 9), now: now), 'Sun 9 Nov 2025');
    expect(FitFormat.isoDate('2026-09-22', now: now), 'Tue 22 Sep');
  });

  test('a length of time is in minutes and hours, never a bare clock', () {
    expect(FitFormat.duration(const Duration(seconds: 20)), 'under 1 min');
    expect(
      FitFormat.duration(const Duration(minutes: 4, seconds: 37)),
      '5 min',
    );
    expect(
      FitFormat.duration(const Duration(minutes: 44, seconds: 23)),
      '44 min',
    );
    expect(
      FitFormat.duration(const Duration(hours: 1, minutes: 5)),
      '1 h 05 min',
    );
    expect(FitFormat.duration(const Duration(hours: 2)), '2 h');
  });

  test('numbers are grouped in thousands', () {
    expect(FitFormat.grouped(2893), '2,893');
    expect(FitFormat.grouped(999), '999');
    expect(FitFormat.grouped(1234567), '1,234,567');
    expect(FitFormat.grouped(-1200), '-1,200');
  });
}
