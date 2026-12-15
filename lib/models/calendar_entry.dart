import 'goal.dart';

enum CalendarEntryKind { birthday, goalDeadline }

/// One entry of the calendar: a birthday or the deadline of a goal.
class CalendarEntry {
  final DateTime date;
  final String title;

  /// Second line below the title, e.g. the progress of a goal.
  final String? subtitle;

  final CalendarEntryKind kind;

  CalendarEntry({
    required this.date,
    required this.title,
    this.subtitle,
    this.kind = CalendarEntryKind.birthday,
  });

  factory CalendarEntry.fromMember(Map<String, dynamic> json) {
    return CalendarEntry(
      date: DateTime.parse(json['birthDate'].toString()),
      title: 'Geburtstag ${json['displayName']}',
    );
  }

  /// Deadline of a goal: 'Deadline von Ziel: "Urlaub"',
  /// 'Erreicht 120,00 € von 500,00 €'.
  factory CalendarEntry.fromGoal(Goal goal) {
    return CalendarEntry(
      date: goal.deadline!,
      title: 'Deadline von Ziel: "${goal.name}"',
      subtitle:
          'Erreicht ${_euro(goal.currentCents)} von ${_euro(goal.targetCents)}',
      kind: CalendarEntryKind.goalDeadline,
    );
  }

  /// Birthdays repeat every year, deadlines happen exactly once.
  bool occursOn(DateTime day) {
    if (kind == CalendarEntryKind.goalDeadline) {
      return date.year == day.year &&
          date.month == day.month &&
          date.day == day.day;
    }
    // DateTime turns Feb 29 into Mar 1 if the year is no leap year.
    final isLeapYear = DateTime(day.year, 2, 29).month == 2;
    if (date.month == 2 && date.day == 29 && !isLeapYear) {
      return day.month == 2 && day.day == 28;
    }
    return date.month == day.month && date.day == day.day;
  }

  static String _euro(int cents) {
    final euros = (cents ~/ 100).toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => '.',
    );
    final rest = (cents % 100).toString().padLeft(2, '0');
    return '$euros,$rest €';
  }
}
