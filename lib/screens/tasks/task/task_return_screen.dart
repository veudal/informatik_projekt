import 'package:flutter/material.dart';

import '../../../models/task.dart';
import '../../../services/api_service.dart';
import '../../../services/task_store.dart';
import '../../../utils/format.dart';
import '../../../widgets/day_picker.dart';

/// Eine als erledigt gemeldete Aufgabe zurückgeben. Titel und Belohnung stehen
/// fest; es gibt nur einen Kommentar und, falls nötig, eine neue Deadline.
class TaskReturnScreen extends StatefulWidget {
  const TaskReturnScreen({super.key, required this.task});

  final Task task;

  @override
  State<TaskReturnScreen> createState() => _TaskReturnScreenState();
}

class _TaskReturnScreenState extends State<TaskReturnScreen> {
  final _store = TaskStore.instance;
  final _commentController = TextEditingController();

  late DateTime _deadline = widget.task.deadline;
  late bool _hasTime = widget.task.hasTime;
  bool _isSaving = false;

  /// Mit abgelaufener Deadline wäre die Aufgabe sofort wieder abgelaufen.
  bool get _deadlinePassed => _returnedTask().dueAt.isBefore(DateTime.now());

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Task _returnedTask() {
    final task = widget.task;
    final comment = _commentController.text.trim();
    return Task(
      id: task.id,
      title: task.title,
      description: task.description,
      createdBy: task.createdBy,
      assigneeId: task.assigneeId,
      rewardCents: task.rewardCents,
      repeat: task.repeat,
      deadline: _deadline,
      hasTime: _hasTime,
      returnComment: comment.isEmpty ? null : comment,
    );
  }

  Future<void> _pickDeadline() async {
    final day = await pickDay(
      context,
      title: 'Neue Deadline wählen',
      selected: _deadline,
    );
    if (day == null) return;
    setState(() {
      final old = widget.task.deadline;
      _hasTime = widget.task.hasTime;
      _deadline = DateTime(day.year, day.month, day.day, old.hour, old.minute);
      // Heute, aber die Uhrzeit ist schon vorbei: dann bis Ende des Tages.
      if (_deadlinePassed) {
        _hasTime = false;
        _deadline = day;
      }
    });
  }

  Future<void> _return() async {
    setState(() => _isSaving = true);
    try {
      await _store.save(_returnedTask());
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(errorText(e))));
      return;
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final task = widget.task;
    final name = _store.nameOf(task.assigneeId);
    final passed = _deadlinePassed;
    final time = _hasTime
        ? ', ${formatTime(_deadline.hour, _deadline.minute)}'
        : '';

    return Scaffold(
      appBar: AppBar(title: const Text('Aufgabe zurückgeben')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            task.title,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '$name · ${formatEuro(task.rewardCents)}',
            style: theme.textTheme.bodyLarge?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 24),
          TextField(
            controller: _commentController,
            textCapitalization: TextCapitalization.sentences,
            minLines: 3,
            maxLines: 6,
            decoration: const InputDecoration(
              labelText: 'Was fehlt noch? (optional)',
              alignLabelWithHint: true,
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 4),
            leading: const Icon(Icons.calendar_month_outlined),
            title: const Text('Deadline'),
            subtitle: Text(
              passed
                  ? 'Abgelaufen – bitte eine neue wählen'
                  : 'Bis ${formatDate(_deadline)}$time',
              style: passed ? TextStyle(color: colors.error) : null,
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: _pickDeadline,
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton.icon(
            onPressed: _isSaving || passed ? null : _return,
            icon: const Icon(Icons.undo_rounded),
            label: Text('An $name zurückgeben'),
          ),
        ),
      ),
    );
  }
}
