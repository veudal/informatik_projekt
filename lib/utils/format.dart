String twoDigits(int n) => n.toString().padLeft(2, '0');

/// 24.12.2026
String formatDate(DateTime d) =>
    '${twoDigits(d.day)}.${twoDigits(d.month)}.${d.year}';

/// 18:05 Uhr
String formatTime(int hour, int minute) =>
    '${twoDigits(hour)}:${twoDigits(minute)} Uhr';

/// 1.234,50 €
String formatEuro(int cents) {
  final euros = (cents ~/ 100).toString().replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => '.',
  );
  return '$euros,${twoDigits(cents % 100)} €';
}
