import 'package:flutter/material.dart';

import '../../../models/task.dart';
import '../../../services/task_store.dart';
import '../../../utils/format.dart';

/// Ältere abgeschlossene Aufgaben, die unter „Erledigt“ keinen Platz mehr
/// haben, die neueste zuerst.
class TaskHistoryScreen extends StatelessWidget {
  const TaskHistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = TaskStore.instance;
    return Scaffold(
      appBar: AppBar(title: const Text('Verlauf')),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final tasks = store.history;
          if (tasks.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text(
                  'Noch nichts im Verlauf.\nUnter „Erledigt“ stehen die '
                  'letzten ${TaskStore.maxRecentFinished} Aufgaben, '
                  'ältere kommen hierher.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: tasks.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (_, i) => _buildCard(tasks[i]),
          );
        },
      ),
    );
  }

  Widget _buildCard(Task task) {
    final details = [
      TaskStore.instance.nameOf(task.assigneeId),
      '${task.archived ? 'Beendet' : 'Erledigt'} am '
          '${formatDate(task.completedAt ?? task.deadline)}',
    ].join(' · ');
    return Card(
      margin: EdgeInsets.zero,
      child: ListTile(
        leading: Icon(
          task.archived ? Icons.flag_outlined : Icons.check_circle_rounded,
        ),
        title: Text(task.title),
        subtitle: Text(
          task.description == null ? details : '$details\n${task.description}',
        ),
        trailing: Text(formatEuro(task.rewardCents)),
      ),
    );
  }
}
