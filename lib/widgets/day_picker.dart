import 'package:flutter/material.dart';
import 'package:table_calendar/table_calendar.dart';

/// Kalender-Fenster ab heute. Gibt den gewählten Tag zurück, null = abgebrochen.
Future<DateTime?> pickDay(
  BuildContext context, {
  required String title,
  DateTime? selected,
}) {
  final now = DateTime.now();
  final today = DateUtils.dateOnly(now);
  return showDialog<DateTime>(
    context: context,
    builder: (dialogContext) => Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 20, 8, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title, style: Theme.of(dialogContext).textTheme.titleLarge),
              TableCalendar<void>(
                locale: 'de_DE',
                firstDay: today,
                lastDay: DateTime(now.year + 5),
                // Eine alte Deadline liegt vor dem ersten wählbaren Tag.
                focusedDay: selected == null || selected.isBefore(today)
                    ? today
                    : selected,
                startingDayOfWeek: StartingDayOfWeek.monday,
                availableCalendarFormats: const {CalendarFormat.month: 'Monat'},
                headerStyle: const HeaderStyle(titleCentered: true),
                selectedDayPredicate: (d) =>
                    selected != null && isSameDay(d, selected),
                onDaySelected: (day, _) =>
                    Navigator.pop(dialogContext, DateUtils.dateOnly(day)),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Abbrechen'),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
