/// China campus civil time (UTC+8), represented by a UTC calendar.
class CampusTime {
  static DateTime wallTime(DateTime instant) =>
      instant.toUtc().add(const Duration(hours: 8));

  static DateTime day(DateTime civil) =>
      DateTime.utc(civil.year, civil.month, civil.day);

  static String monthKey(DateTime civil) =>
      civil.toIso8601String().substring(0, 7);

  static String dateKey(DateTime civil) =>
      civil.toIso8601String().substring(0, 10);

  static DateTime? parseDate(String raw) {
    final match = RegExp(
      r'^(\d{4})-(\d{2})-(\d{2})(?:[T ]\d{2}:\d{2}(?::\d{2}(?:\.\d+)?)?(?:Z|[+-]\d{2}:?\d{2})?)?$',
    ).firstMatch(raw.trim());
    if (match == null) return null;
    final y = int.parse(match[1]!);
    final m = int.parse(match[2]!);
    final d = int.parse(match[3]!);
    final date = DateTime.utc(y, m, d);
    return date.year == y && date.month == m && date.day == d ? date : null;
  }

  /// HH:mm, HH:mm:ss or numeric HHmm.
  static DateTime? at(DateTime date, String raw) {
    final value = raw.trim();
    final parts = value.split(':');
    int? hour;
    int? minute;
    var second = 0;
    if (parts.length == 2 || parts.length == 3) {
      hour = int.tryParse(parts[0]);
      minute = int.tryParse(parts[1]);
      if (parts.length == 3) {
        final parsed = int.tryParse(parts[2]);
        if (parsed == null) return null;
        second = parsed;
      }
    } else if (RegExp(r'^\d{1,4}$').hasMatch(value)) {
      final clock = int.parse(value);
      hour = clock ~/ 100;
      minute = clock % 100;
    }
    if (hour == null ||
        minute == null ||
        hour < 0 ||
        hour > 23 ||
        minute < 0 ||
        minute > 59 ||
        second < 0 ||
        second > 59) {
      return null;
    }
    return DateTime.utc(date.year, date.month, date.day, hour, minute, second);
  }

  static DateTime weekStart(DateTime civil) =>
      day(civil).subtract(Duration(days: civil.weekday - DateTime.monday));

  static DateTime nextWeekStart(DateTime civil) =>
      weekStart(civil).add(const Duration(days: 7));

  static Set<String> remainingWeekMonths(DateTime instant) {
    final today = day(wallTime(instant));
    final sunday = nextWeekStart(today).subtract(const Duration(days: 1));
    return {monthKey(today), monthKey(sunday)};
  }
}
