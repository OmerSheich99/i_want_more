/// Local calendar day as yyyy-MM-dd, used to find "today's" meal session.
String dateKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

/// "28.12" of a [dateKey] such as "2026-12-28", for staff screens.
String dayMonth(String key) {
  final [_, month, day] = key.split('-');
  return '$day.$month';
}

/// Where the app takes the time from; injected in tests.
typedef Clock = DateTime Function();

/// Local time as HH:mm, for staff screens (e.g. "12:41").
String hourMinute(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:'
    '${d.minute.toString().padLeft(2, '0')}';
