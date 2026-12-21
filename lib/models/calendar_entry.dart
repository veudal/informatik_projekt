import '../utils/format.dart';
import 'goal.dart';
import 'task.dart';

enum CalendarEntryKind { birthday, goalDeadline, taskDeadline }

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
          'Erreicht ${formatEuro(goal.currentCents)} von ${formatEuro(goal.targetCents)}',
      kind: CalendarEntryKind.goalDeadline,
    );
  }

  /// Deadline of an accepted task: 'Aufgabe: "Rasen mähen" (Lena)',
  /// 'Belohnung 4,00 €'.
  factory CalendarEntry.fromTask(Task task, String assigneeName) {
    return CalendarEntry(
      date: task.deadline,
      title: 'Aufgabe: "${task.title}" ($assigneeName)',
      subtitle: 'Belohnung ${formatEuro(task.rewardCents)}',
      kind: CalendarEntryKind.taskDeadline,
    );
  }

  /// Birthdays repeat every year, deadlines happen exactly once.
  bool occursOn(DateTime day) {
    if (kind != CalendarEntryKind.birthday) {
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
}
