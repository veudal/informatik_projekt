import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:informatik_projekt/models/task.dart';
import 'package:informatik_projekt/screens/tasks/tasks_screen.dart';
import 'package:informatik_projekt/services/task_store.dart';

import 'fake_task_api.dart';

void main() {
  Task openTask(String title, {int days = 3}) =>
      testTask(title, days: days, status: TaskStatus.open, assigneeId: null);

  Future<FakeTaskApi> open(WidgetTester tester, List<Task> tasks) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = FakeTaskApi(tasks);
    TaskStore.instance.resetForTest(api);
    await tester.pumpWidget(const MaterialApp(home: TasksScreen()));
    await tester.pumpAndSettle();
    return api;
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('offene Aufgabe auf der Karte annehmen', (tester) async {
    final api = await open(tester, [openTask('Müll')]);
    await tap(tester, find.text('Annehmen'));

    expect(api.calls, ['accept Müll']);
    expect(find.text('Offen (0)'), findsOneWidget);
    await tap(tester, find.text('Angenommen (1)'));
    expect(find.textContaining('Lena'), findsOneWidget);
    expect(find.text('Annehmen'), findsNothing);
  });

  testWidgets('offene Aufgabe in den Details annehmen', (tester) async {
    final api = await open(tester, [openTask('Müll')]);
    await tap(tester, find.text('Müll'));
    await tap(
      tester,
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.text('Annehmen'),
      ),
    );

    expect(api.calls, ['accept Müll']);
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('Angenommen (1)'), findsOneWidget);
  });

  testWidgets('die eigene Aufgabe kann man nicht annehmen', (tester) async {
    await open(tester, [
      testTask(
        'Meine',
        status: TaskStatus.open,
        assigneeId: null,
        createdBy: 'lena',
      ),
    ]);
    expect(find.text('Annehmen'), findsNothing);
    await tap(tester, find.text('Meine'));
    expect(find.text('Annehmen'), findsNothing);
    expect(TaskStore.instance.assignable(null), {'max': 'Max'});
  });

  testWidgets('abgelaufene Aufgaben kann niemand annehmen', (tester) async {
    await open(tester, [openTask('Alt', days: -2)]);
    await tap(tester, find.text('Abgelaufen (1)'));
    expect(find.text('Annehmen'), findsNothing);
    await tap(tester, find.text('Alt'));
    expect(find.text('Annehmen'), findsNothing);
  });

  testWidgets('war jemand schneller, wird die Liste neu geladen', (
    tester,
  ) async {
    final api = await open(tester, [openTask('Müll')]);
    api
      ..tasks = [testTask('Müll')]
      ..acceptFailsWith = 'Diese Aufgabe ist nicht mehr offen.';
    await tap(tester, find.text('Annehmen'));

    expect(find.text('Diese Aufgabe ist nicht mehr offen.'), findsOneWidget);
    expect(find.text('Angenommen (1)'), findsOneWidget);
  });
}
