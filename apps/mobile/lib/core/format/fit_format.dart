/// Beta 6.7.1 (UI rules): one way to write a date and a length of time
/// everywhere in FITOS.
///
/// * A date is "Mon 9 Nov", with the year only when it is not this year:
///   "Mon 9 Nov 2025". Never "2026-11-09" or "09.11.2026".
/// * A length of time is "44 min" or "1 h 05 min"; under a minute "under
///   1 min". A live clock (a timer that is running) stays "4:37".
library;

abstract final class FitFormat {
  static const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  static const _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  /// "Mon 9 Nov", or "Mon 9 Nov 2025" outside [now]'s year.
  static String date(DateTime d, {DateTime? now}) {
    final year = (now ?? DateTime.now()).year;
    final base = '${_days[d.weekday - 1]} ${d.day} ${_months[d.month - 1]}';
    return d.year == year ? base : '$base ${d.year}';
  }

  /// The same for a local calendar date "YYYY-MM-DD".
  static String isoDate(String iso, {DateTime? now}) {
    final p = iso.split('-').map(int.parse).toList();
    return date(DateTime(p[0], p[1], p[2]), now: now);
  }

  /// "44 min", "1 h 05 min", "2 h", "under 1 min".
  static String duration(Duration d) {
    final minutes = d.inSeconds ~/ 60 + (d.inSeconds % 60 >= 30 ? 1 : 0);
    if (minutes < 1) return 'under 1 min';
    if (minutes < 60) return '$minutes min';
    final h = minutes ~/ 60;
    final m = minutes % 60;
    return m == 0 ? '$h h' : '$h h ${m.toString().padLeft(2, '0')} min';
  }

  /// A whole number with thousands separators: 2893 -> "2,893".
  static String grouped(num n) {
    final s = n.round().abs().toString();
    final b = StringBuffer(n < 0 ? '-' : '');
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
      b.write(s[i]);
    }
    return b.toString();
  }
}
