import 'package:flutter/material.dart';

import '../../../models/task.dart';
import '../../../services/api_service.dart';
import '../../../services/task_store.dart';
import '../../../utils/format.dart';
import '../../../widgets/pill_selector.dart';
import 'task_edit_screen.dart';
import 'task_return_screen.dart';

/// Aufgabenliste (bisher nur die Eltern-Ansicht).
class TaskListTab extends StatefulWidget {
  const TaskListTab({super.key});

  @override
  State<TaskListTab> createState() => _TaskListTabState();
}

class _TaskListTabState extends State<TaskListTab> {
  final _store = TaskStore.instance;
  TaskFilter _filter = TaskFilter.open;

  @override
  void initState() {
    super.initState();
    // Neu angemeldet: keine Daten eines vorherigen Benutzers zeigen.
    _store
      ..clear()
      ..load()
      // Zeigt Änderungen der anderen sofort, z. B. wenn jemand annimmt.
      ..watch();
  }

  @override
  void dispose() {
    _store.unwatch();
    super.dispose();
  }

  void _retry() {
    _store.load();
    setState(() {}); // zeigt den Ladekreis
  }

  /// Führt eine Änderung aus; bei einem Fehler erscheint dessen Meldung.
  Future<bool> _run(Future<void> Function() action) async {
    try {
      await action();
      return true;
    } catch (e) {
      _snack(errorText(e));
      return false;
    }
  }

  // ---------------------------------------------------------------------------
  // Formatierung
  // ---------------------------------------------------------------------------

  static String _deadlineText(Task task, DateTime now) {
    final d = task.deadline;
    final time = task.hasTime ? ', ${formatTime(d.hour, d.minute)}' : '';
    if (task.status == TaskStatus.done) {
      final c = task.completedAt;
      return c == null ? 'Erledigt' : 'Erledigt am ${formatDate(c)}';
    }
    if (task.isExpired(now)) return 'Abgelaufen am ${formatDate(d)}$time';
    if (DateUtils.isSameDay(d, now)) return 'Heute$time';
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    if (DateUtils.isSameDay(d, tomorrow)) return 'Morgen$time';
    return 'Bis ${formatDate(d)}$time';
  }

  void _snack(String text, {SnackBarAction? action}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(text),
          action: action,
          duration: const Duration(seconds: 3),
          // Sonst bleibt die Meldung mit "Rückgängig" dauerhaft stehen.
          persist: false,
        ),
      );
  }

  // ---------------------------------------------------------------------------
  // Aktionen
  // ---------------------------------------------------------------------------

  void _openEditor([Task? task]) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => TaskEditScreen(task: task)),
    );
  }

  void _openReturn(Task task) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => TaskReturnScreen(task: task)),
    );
  }

  /// Der angemeldete Benutzer übernimmt die Aufgabe.
  Future<void> _accept(Task task) async {
    if (!await _run(() => _store.accept(task))) return;
    _snack('„${task.title}“ angenommen');
  }

  bool _canMarkDone(Task task, DateTime now) =>
      _store.isMine(task) && task.canMarkDone(now);

  Future<void> _markDone(Task task) async {
    if (!await _run(() => _store.markDone(task))) return;
    _snack('„${task.title}“ als erledigt gemeldet – wartet auf Bestätigung');
  }

  /// Ein Elternteil hakt die Aufgabe ab: Die Belohnung wird überwiesen.
  Future<void> _confirm(Task task) async {
    final name = _store.nameOf(task.assigneeId);
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Aufgabe bestätigen?'),
        content: Text(
          '„${task.title}“ ist erledigt. '
          '${formatEuro(task.rewardCents)} werden an $name überwiesen.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Abbrechen'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Bestätigen & überweisen'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    if (!await _run(() => _store.approve(task))) return;
    _snack('${formatEuro(task.rewardCents)} an $name überwiesen');
  }

  void _delete(Task task) {
    _run(() => _store.delete(task));
    _snack(
      '„${task.title}“ gelöscht',
      action: SnackBarAction(
        label: 'Rückgängig',
        onPressed: () => _run(() => _store.restore(task)),
      ),
    );
  }

  void _finish(Task task) {
    _run(() => _store.end(task));
    _snack(
      '„${task.title}“ beendet – steht jetzt unter „Erledigt“',
      action: SnackBarAction(
        label: 'Rückgängig',
        onPressed: () => _run(() => _store.reopen(task)),
      ),
    );
  }

  void _showDetails(Task task) {
    final now = DateTime.now();
    final canConfirm =
        task.status == TaskStatus.waitingForReview && !task.isExpired(now);
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => _TaskDetails(
        task: task,
        deadlineText: _deadlineText(task, now),
        assigneeName: _store.nameOf(task.assigneeId),
        onAccept: _store.canAccept(task, now)
            ? () {
                Navigator.pop(sheetContext);
                _accept(task);
              }
            : null,
        onMarkDone: _canMarkDone(task, now)
            ? () {
                Navigator.pop(sheetContext);
                _markDone(task);
              }
            : null,
        // Gemeldete Aufgaben werden geprüft: bestätigen oder zurückgeben.
        onReturn:
            task.status == TaskStatus.waitingForReview &&
                _store.canApprove(task)
            ? () {
                Navigator.pop(sheetContext);
                _openReturn(task);
              }
            : null,
        // Bezahlte Aufgaben ändert auch der Server nicht mehr.
        onEdit:
            task.status == TaskStatus.done ||
                task.status == TaskStatus.waitingForReview
            ? null
            : () {
                Navigator.pop(sheetContext);
                _openEditor(task);
              },
        // Abgelaufene müssen erst beendet werden.
        onDelete: task.isExpired(now) && !task.archived
            ? null
            : () {
                Navigator.pop(sheetContext);
                _delete(task);
              },
        showConfirm:
            _store.canApprove(task) &&
            task.status != TaskStatus.done &&
            task.assigneeId != null &&
            !task.isExpired(now),
        onConfirm: canConfirm
            ? () {
                Navigator.pop(sheetContext);
                _confirm(task);
              }
            : null,
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Aufbau
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _store,
      builder: (context, _) {
        // Beim Neuladen bleibt die alte Liste stehen.
        if (_store.tasks.isEmpty && _store.isLoading) {
          return const Center(child: CircularProgressIndicator());
        }
        if (_store.tasks.isEmpty && _store.error != null) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_store.error!),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: _retry,
                  child: const Text('Erneut versuchen'),
                ),
              ],
            ),
          );
        }
        final now = DateTime.now();
        final finished = _store.recentFinished;
        // Abgeschlossene kommen getrennt: ältere stehen nur im Verlauf.
        final all = _store.tasks.where((t) => !t.isFinished).toList()
          ..sort((a, b) => a.dueAt.compareTo(b.dueAt));
        List<Task> inFilter(TaskFilter f) =>
            all.where((t) => t.filter(now) == f).toList();
        final counts = {
          for (final f in TaskFilter.values)
            f:
                inFilter(f).length +
                (f == TaskFilter.expired ? finished.length : 0),
        };
        final visible = inFilter(_filter);

        return Scaffold(
          floatingActionButton: FloatingActionButton(
            // Der Ziele-Tab hat auch so einen Button; gleiche Tags stören sich.
            heroTag: null,
            tooltip: 'Aufgabe erstellen',
            onPressed: () => _openEditor(),
            child: const Icon(Icons.add),
          ),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: SizedBox(
                  width: double.infinity,
                  child: PillSelector<TaskFilter>(
                    values: TaskFilter.values,
                    value: _filter,
                    labelOf: (f) => switch (f) {
                      TaskFilter.open => 'Offen (${counts[f]})',
                      TaskFilter.accepted => 'Angenommen (${counts[f]})',
                      TaskFilter.expired => 'Abgelaufen (${counts[f]})',
                    },
                    onChanged: (f) => setState(() => _filter = f),
                  ),
                ),
              ),
              Expanded(
                child: _filter == TaskFilter.expired
                    ? _buildExpiredList(visible, finished, now)
                    : _buildList(visible, now),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildList(List<Task> tasks, DateTime now) {
    if (tasks.isEmpty) {
      return _Empty(
        icon: _filter == TaskFilter.open
            ? Icons.assignment_outlined
            : Icons.assignment_ind_outlined,
        text: _filter == TaskFilter.open
            ? 'Keine offenen Aufgaben.\nTippe auf +, um eine zu erstellen.'
            : 'Keine angenommenen Aufgaben.',
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      itemCount: tasks.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, i) => _buildCard(tasks[i], now),
    );
  }

  /// Oben die abgelaufenen, darunter die erledigten Aufgaben.
  /// Gewischt wird immer von rechts nach links: Abgelaufene werden beendet
  /// (stehen dann unter „Erledigt“), Erledigte gelöscht.
  Widget _buildExpiredList(List<Task> expired, List<Task> done, DateTime now) {
    if (expired.isEmpty && done.isEmpty) {
      return const _Empty(
        icon: Icons.timer_off_outlined,
        text: 'Keine abgelaufenen oder erledigten Aufgaben.',
      );
    }
    final theme = Theme.of(context);
    Widget hint(String text) => Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        text,
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
    Widget header(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
      child: Text(
        text,
        style: theme.textTheme.titleSmall?.copyWith(
          color: theme.colorScheme.primary,
        ),
      ),
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
      children: [
        if (expired.isNotEmpty) ...[
          header('Abgelaufen'),
          hint('← nach links wischen: beenden'),
          for (final t in expired)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _swipeable(t, now, canFinish: true),
            ),
        ],
        if (done.isNotEmpty) ...[
          header('Erledigt'),
          for (final t in done)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _swipeable(t, now, canFinish: false),
            ),
        ],
      ],
    );
  }

  Widget _swipeable(Task task, DateTime now, {required bool canFinish}) {
    final colors = Theme.of(context).colorScheme;
    Widget background(Color color, IconData icon, String text) => Container(
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white),
          const SizedBox(width: 8),
          Text(text, style: const TextStyle(color: Colors.white)),
        ],
      ),
    );

    return Dismissible(
      key: ObjectKey(task),
      direction: DismissDirection.endToStart,
      background: canFinish
          ? background(Colors.green, Icons.flag_outlined, 'Beenden')
          : background(colors.error, Icons.delete_outline, 'Löschen'),
      onDismissed: (_) => canFinish ? _finish(task) : _delete(task),
      child: _buildCard(task, now),
    );
  }

  Widget _buildCard(Task task, DateTime now) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final expired = task.isExpired(now);
    final done = task.status == TaskStatus.done;
    final waiting = task.status == TaskStatus.waitingForReview && !expired;
    final (icon, iconColor) = done
        ? (Icons.check_circle_rounded, Colors.green)
        : expired
        ? (Icons.timer_off_outlined, colors.outline)
        : waiting
        ? (Icons.hourglass_top_rounded, colors.tertiary)
        : (Icons.radio_button_unchecked, colors.outline);
    final muted = done || expired;

    final subtitle = [
      _store.nameOf(task.assigneeId),
      _deadlineText(task, now),
      if (task.archived) 'Beendet',
      if (task.repeat != TaskRepeat.once) task.repeat.label,
    ].join(' · ');

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _showDetails(task),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 10, 16, 10),
          child: Column(
            children: [
              Row(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Icon(icon, color: iconColor),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          task.title,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: muted ? colors.onSurfaceVariant : null,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: expired && !done
                                ? colors.error
                                : colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: muted
                          ? colors.surfaceContainerHighest
                          : colors.primaryContainer,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      formatEuro(task.rewardCents),
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: muted
                            ? colors.onSurfaceVariant
                            : colors.onPrimaryContainer,
                      ),
                    ),
                  ),
                ],
              ),
              if (task.returnComment != null && !waiting && !done)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 0, 0),
                  child: Row(
                    children: [
                      Icon(Icons.undo_rounded, size: 18, color: colors.error),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Zurückgegeben: ${task.returnComment}',
                          style: theme.textTheme.bodyMedium,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              if (_store.canAccept(task, now) || _canMarkDone(task, now))
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton.tonal(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 36),
                      ),
                      onPressed: () =>
                          _store.canAccept(task, now) ? _accept(task) : _markDone(task),
                      child: Text(
                        _store.canAccept(task, now)
                            ? 'Annehmen'
                            : 'Als erledigt melden',
                      ),
                    ),
                  ),
                ),
              if (waiting)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 0, 0),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${_store.nameOf(task.assigneeId)} hat die Aufgabe erledigt',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colors.tertiary,
                          ),
                        ),
                      ),
                      if (_store.canApprove(task))
                        FilledButton.tonal(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 36),
                          ),
                          onPressed: () => _confirm(task),
                          child: const Text('Bestätigen'),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Fenster mit allen Details einer Aufgabe.
class _TaskDetails extends StatelessWidget {
  const _TaskDetails({
    required this.task,
    required this.assigneeName,
    required this.deadlineText,
    required this.onAccept,
    required this.onMarkDone,
    required this.onReturn,
    required this.onEdit,
    required this.onDelete,
    required this.showConfirm,
    required this.onConfirm,
  });

  final Task task;
  final String assigneeName;
  final String deadlineText;

  /// Null = die Aufgabe ist nicht mehr offen.
  final VoidCallback? onAccept;

  /// Null = nicht die eigene Aufgabe oder nicht in Bearbeitung.
  final VoidCallback? onMarkDone;

  /// Null = nichts zu prüfen oder nicht berechtigt.
  final VoidCallback? onReturn;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  /// Button zeigen; ohne [onConfirm] ist er ausgegraut.
  final bool showConfirm;
  final VoidCallback? onConfirm;

  String get _statusText => switch (task.status) {
    TaskStatus.open => 'Offen – noch nicht angenommen',
    TaskStatus.accepted => 'Angenommen – in Bearbeitung',
    TaskStatus.waitingForReview => 'Erledigt – wartet auf Bestätigung',
    TaskStatus.done => 'Bestätigt & überwiesen',
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget row(IconData icon, String label, String value) => ListTile(
      dense: true,
      leading: Icon(icon),
      title: Text(label, style: theme.textTheme.bodySmall),
      subtitle: Text(value, style: theme.textTheme.bodyLarge),
    );

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                task.title,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (task.description != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Text(
                  task.description!,
                  style: theme.textTheme.bodyLarge,
                ),
              ),
            const SizedBox(height: 8),
            row(Icons.euro_rounded, 'Belohnung', formatEuro(task.rewardCents)),
            row(Icons.person_outline, 'Zugewiesen an', assigneeName),
            row(Icons.calendar_month_outlined, 'Deadline', deadlineText),
            row(Icons.repeat_rounded, 'Wiederholen', task.repeat.label),
            row(
              Icons.info_outline,
              'Status',
              task.archived
                  ? 'Beendet'
                  : task.isExpired(DateTime.now())
                  ? 'Abgelaufen'
                  : _statusText,
            ),
            if (task.returnComment != null)
              row(
                Icons.undo_rounded,
                'Kommentar zur Rückgabe',
                task.returnComment!,
              ),
            const SizedBox(height: 16),
            if (onAccept != null) ...[
              FilledButton.icon(
                onPressed: onAccept,
                icon: const Icon(Icons.back_hand_outlined),
                label: const Text('Annehmen'),
              ),
              const SizedBox(height: 8),
            ],
            if (onMarkDone != null) ...[
              FilledButton.icon(
                onPressed: onMarkDone,
                icon: const Icon(Icons.task_alt_rounded),
                label: const Text('Als erledigt melden'),
              ),
              const SizedBox(height: 8),
            ],
            if (showConfirm) ...[
              FilledButton.icon(
                onPressed: onConfirm,
                icon: const Icon(Icons.check_rounded),
                label: const Text('Abhaken & überweisen'),
              ),
              const SizedBox(height: 8),
            ],
            Row(
              children: [
                if (onDelete != null)
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: onDelete,
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('Löschen'),
                    ),
                  ),
                if (onDelete != null && (onEdit != null || onReturn != null))
                  const SizedBox(width: 12),
                if (onReturn != null)
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: onReturn,
                      icon: const Icon(Icons.undo_rounded),
                      label: const Text('Zurückgeben'),
                    ),
                  ),
                if (onEdit != null)
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: onEdit,
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('Bearbeiten'),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: theme.colorScheme.outline),
            const SizedBox(height: 16),
            Text(
              text,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
