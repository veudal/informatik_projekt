import 'package:flutter/material.dart';
import 'package:table_calendar/table_calendar.dart';

import '../../../models/task.dart';
import '../../../services/api_service.dart';
import '../../../services/task_store.dart';
import '../../../utils/format.dart';
import '../../../widgets/boxed_icon_button.dart';
import '../../../widgets/pill_selector.dart';
import '../../../widgets/reward_stepper.dart';

/// Aufgabe erstellen (ohne [task]) oder bearbeiten (mit [task]).
class TaskEditScreen extends StatefulWidget {
  const TaskEditScreen({super.key, this.task});

  final Task? task;

  @override
  State<TaskEditScreen> createState() => _TaskEditScreenState();
}

class _TaskEditScreenState extends State<TaskEditScreen> {
  final _store = TaskStore.instance;
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _commentController = TextEditingController();

  String? _assigneeId;
  TaskRepeat _repeat = TaskRepeat.once;
  DateTime? _day;

  /// Bleibt beim Ausschalten erhalten, damit die Eingabe beim
  /// Wiedereinschalten noch da ist.
  TimeOfDay? _time;
  bool _timeOn = false;
  int _rewardCents = 100;

  /// Vorlage zu dieser Aufgabe; der Stern ist an, solange es sie gibt.
  String? _templateId;

  /// Die Vorlage wurde gerade hier per Stern angelegt. Spätere Eingaben
  /// übernimmt sie dann beim Speichern der Aufgabe.
  bool _templateIsNew = false;
  bool _isTogglingFavorite = false;
  bool _showErrors = false;
  bool _isSaving = false;

  bool get _isEdit => widget.task != null;

  TaskTemplate? get _template =>
      _store.templates.where((t) => t.id == _templateId).firstOrNull;

  /// Das Kind hat die Aufgabe als erledigt gemeldet: Statt zu speichern,
  /// geben die Eltern sie mit einem Kommentar zurück.
  bool get _isReturn => widget.task?.status == TaskStatus.waitingForReview;

  /// Gewählte Deadline; ohne Uhrzeit nur der Tag.
  DateTime? get _deadline {
    final day = _day;
    final time = _timeOn ? _time : null;
    if (day == null || time == null) return day;
    return DateTime(day.year, day.month, day.day, time.hour, time.minute);
  }

  /// Liegt die Deadline schon in der Vergangenheit? Eine unveränderte alte
  /// Deadline ist beim reinen Bearbeiten erlaubt, beim Zurückgeben nicht,
  /// weil die Aufgabe sonst sofort wieder abgelaufen wäre.
  bool get _deadlinePassed {
    final deadline = _deadline;
    if (deadline == null) return false;
    final old = widget.task;
    if (old != null &&
        !_isReturn &&
        old.hasTime == _timeOn &&
        old.deadline == deadline) {
      return false;
    }
    final now = DateTime.now();
    return _timeOn
        ? !deadline.isAfter(now)
        : deadline.isBefore(DateUtils.dateOnly(now));
  }

  @override
  void initState() {
    super.initState();
    final task = widget.task;
    if (task != null) {
      _titleController.text = task.title;
      _descriptionController.text = task.description ?? '';
      _assigneeId = task.assigneeId;
      _repeat = task.repeat;
      _day = DateUtils.dateOnly(task.deadline);
      _timeOn = task.hasTime;
      if (task.hasTime) _time = TimeOfDay.fromDateTime(task.deadline);
      _rewardCents = task.rewardCents;
      _templateId = _store.templateFor(task.title)?.id;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _commentController.dispose();
    super.dispose();
  }

  String get _weekdayName => const [
    'Montag',
    'Dienstag',
    'Mittwoch',
    'Donnerstag',
    'Freitag',
    'Samstag',
    'Sonntag',
  ][_day!.weekday - 1];

  String get _dateHint {
    final day = _day;
    if (day == null) return 'Tag wählen';
    return switch (_repeat) {
      TaskRepeat.once => formatDate(day),
      TaskRepeat.weekly => 'Jeden $_weekdayName, ab ${formatDate(day)}',
      TaskRepeat.monthly => 'Jeden ${day.day}. im Monat, ab ${formatDate(day)}',
    };
  }

  // ---------------------------------------------------------------------------
  // Auswahl-Fenster
  // ---------------------------------------------------------------------------

  Future<void> _pickTemplate() async {
    final template = await showModalBottomSheet<TaskTemplate>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => ListenableBuilder(
        listenable: _store,
        builder: (sheetContext, _) {
          final templates = _store.templates;
          return SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                  child: Text(
                    'Vorlagen & Favoriten',
                    style: Theme.of(sheetContext).textTheme.titleLarge,
                  ),
                ),
                if (templates.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'Noch keine Vorlagen. Markiere eine Aufgabe unten mit dem '
                      'Stern, um sie als Vorlage zu speichern.',
                    ),
                  ),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final t in templates)
                        ListTile(
                          leading: const Icon(
                            Icons.star_rounded,
                            color: Colors.amber,
                          ),
                          title: Text(t.title),
                          subtitle: Text(
                            '${formatEuro(t.rewardCents)} · ${t.repeat.label}',
                          ),
                          trailing: IconButton(
                            tooltip: 'Vorlage entfernen',
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () => _removeTemplate(t.id),
                          ),
                          onTap: () => Navigator.pop(sheetContext, t),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],
            ),
          );
        },
      ),
    );
    if (template == null) return;
    setState(() {
      _titleController.text = template.title;
      _descriptionController.text = template.description ?? '';
      _rewardCents = template.rewardCents;
      _repeat = template.repeat;
      _templateId = template.id;
      _templateIsNew = false;
    });
  }

  Future<void> _pickAssignee() async {
    // Rückgabe: '' = jeder, sonst User-ID; null = abgebrochen.
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: const Text('Wem zuweisen?'),
        children: [
          _assigneeOption(
            dialogContext,
            id: '',
            name: 'Jeder',
            subtitle: 'Wer zuerst annimmt, bekommt die Aufgabe',
            icon: Icons.groups_outlined,
          ),
          const Divider(),
          for (final m in _store.members.entries)
            _assigneeOption(
              dialogContext,
              id: m.key,
              name: m.value.isEmpty ? 'Unbenannt' : m.value,
              icon: Icons.person_outline,
            ),
        ],
      ),
    );
    if (result == null) return;
    setState(() {
      _assigneeId = result.isEmpty ? null : result;
    });
  }

  Widget _assigneeOption(
    BuildContext dialogContext, {
    required String id,
    required String name,
    String? subtitle,
    required IconData icon,
  }) {
    final selected = (_assigneeId ?? '') == id;
    return ListTile(
      leading: CircleAvatar(child: Icon(icon)),
      title: Text(name),
      subtitle: subtitle == null ? null : Text(subtitle),
      trailing: selected ? const Icon(Icons.check_rounded) : null,
      onTap: () => Navigator.pop(dialogContext, id),
    );
  }

  Future<void> _pickDay() async {
    final now = DateTime.now();
    final today = DateUtils.dateOnly(now);
    final picked = await showDialog<DateTime>(
      context: context,
      builder: (dialogContext) => Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 20, 8, 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _repeat == TaskRepeat.once
                      ? 'Tag wählen'
                      : 'Ersten Termin wählen',
                  style: Theme.of(dialogContext).textTheme.titleLarge,
                ),
                TableCalendar<void>(
                  locale: 'de_DE',
                  firstDay: today,
                  lastDay: DateTime(now.year + 5),
                  // Eine alte Deadline liegt vor dem ersten wählbaren Tag.
                  focusedDay: _day == null || _day!.isBefore(today)
                      ? today
                      : _day!,
                  startingDayOfWeek: StartingDayOfWeek.monday,
                  availableCalendarFormats: const {
                    CalendarFormat.month: 'Monat',
                  },
                  headerStyle: const HeaderStyle(titleCentered: true),
                  selectedDayPredicate: (d) =>
                      _day != null && isSameDay(d, _day),
                  onDaySelected: (selected, _) => Navigator.pop(
                    dialogContext,
                    DateUtils.dateOnly(selected),
                  ),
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
    if (picked != null) setState(() => _day = picked);
  }

  /// Uhrzeit-Fenster nur mit Eingabefeldern (ohne Uhr-Ansicht).
  /// Gibt true zurück, wenn eine Uhrzeit gewählt wurde.
  Future<bool> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _time ?? const TimeOfDay(hour: 18, minute: 0),
      initialEntryMode: TimePickerEntryMode.inputOnly,
      helpText: 'Uhrzeit eingeben',
      cancelText: 'Abbrechen',
      hourLabelText: 'Stunde',
      minuteLabelText: 'Minute',
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (picked == null) return false;
    setState(() => _time = picked);
    return true;
  }

  /// Beim Einschalten: die vorherige Uhrzeit bleibt erhalten;
  /// nur ohne vorherige Eingabe öffnet sich das Fenster.
  Future<void> _toggleTime(bool on) async {
    if (!on) {
      setState(() => _timeOn = false);
      return;
    }
    if (_time != null || await _pickTime()) {
      setState(() => _timeOn = true);
    }
  }

  // ---------------------------------------------------------------------------
  // Speichern
  // ---------------------------------------------------------------------------

  void _snack(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  Future<void> _save() async {
    final title = _titleController.text.trim();
    final deadline = _deadline;
    if (title.isEmpty ||
        deadline == null ||
        _deadlinePassed ||
        _rewardCents <= 0) {
      setState(() => _showErrors = true);
      return;
    }
    final task = _buildTask(deadline);

    setState(() => _isSaving = true);
    try {
      await _store.save(task);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      _snack(errorText(e));
      return;
    }
    try {
      await _updateNewTemplate(task);
    } catch (_) {
      // Die Aufgabe selbst ist gespeichert, also trotzdem schließen.
      if (mounted) _snack('Vorlage konnte nicht aktualisiert werden.');
    }
    if (mounted) Navigator.pop(context);
  }

  /// Die Eingaben als Aufgabe. Den Status (offen, angenommen, ...) leitet
  /// der Server daraus ab.
  Task _buildTask(DateTime deadline) {
    String? textOrNull(TextEditingController controller) {
      final text = controller.text.trim();
      return text.isEmpty ? null : text;
    }

    return Task(
      id: widget.task?.id ?? '',
      title: _titleController.text.trim(),
      description: textOrNull(_descriptionController),
      assigneeId: _assigneeId,
      rewardCents: _rewardCents,
      repeat: _repeat,
      deadline: deadline,
      hasTime: _timeOn,
      returnComment: textOrNull(_commentController),
    );
  }

  /// Stern: speichert die Eingaben sofort als Vorlage oder entfernt sie.
  Future<void> _toggleFavorite() async {
    final title = _titleController.text.trim();
    final current = _template;
    if (current == null && (title.isEmpty || _rewardCents <= 0)) {
      _snack('Für eine Vorlage fehlen noch Titel oder Belohnung.');
      return;
    }
    setState(() => _isTogglingFavorite = true);
    try {
      if (current != null) {
        await _store.removeTemplate(current.id);
        _templateId = null;
        _templateIsNew = false;
        if (mounted) _snack('Aus den Vorlagen entfernt');
      } else {
        final existing = _store.templateFor(title);
        // Vorlagen haben keine Deadline, der Wert wird nicht mitgeschickt.
        final template =
            existing ??
            await _store.addTemplate(_buildTask(_day ?? DateTime.now()));
        _templateId = template.id;
        _templateIsNew = existing == null;
        if (mounted) {
          _snack(
            existing == null
                ? 'In den Vorlagen gespeichert'
                : 'Es gibt schon eine Vorlage mit diesem Titel',
          );
        }
      }
    } catch (e) {
      if (mounted) _snack(errorText(e));
    }
    if (mounted) setState(() => _isTogglingFavorite = false);
  }

  /// Wurde nach dem Stern noch etwas geändert, wird die Vorlage ersetzt.
  Future<void> _updateNewTemplate(Task task) async {
    final old = _template;
    if (!_templateIsNew || old == null) return;
    if (old.title == task.title &&
        old.description == task.description &&
        old.rewardCents == task.rewardCents &&
        old.repeat == task.repeat) {
      return;
    }
    await _store.addTemplate(task);
    await _store.removeTemplate(old.id);
  }

  Future<void> _removeTemplate(String id) async {
    try {
      await _store.removeTemplate(id);
      if (mounted) setState(() {}); // der Stern kann dadurch ausgehen
    } catch (e) {
      if (mounted) _snack(errorText(e));
    }
  }

  /// Eingabefeld ohne eigenen Rahmen (sitzt in einer gemeinsamen Fläche).
  InputDecoration _plainInput({
    required String hint,
    TextStyle? hintStyle,
    IconData? icon,
    Color? iconColor,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: hintStyle,
      border: InputBorder.none,
      enabledBorder: InputBorder.none,
      focusedBorder: InputBorder.none,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(vertical: 14),
      prefixIcon: icon == null
          ? null
          : Padding(
              padding: const EdgeInsets.only(right: 10),
              child: Icon(icon, size: 22, color: iconColor),
            ),
      prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final titleMissing = _showErrors && _titleController.text.trim().isEmpty;
    final dayMissing = _showErrors && _day == null;
    final deadlinePassed = _deadlinePassed;
    final isFavorite = _template != null;

    Widget sectionLabel(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
      child: Text(
        text,
        style: theme.textTheme.titleSmall?.copyWith(color: colors.primary),
      ),
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? 'Aufgabe bearbeiten' : 'Neue Aufgabe'),
        actions: [
          if (!_isEdit)
            BoxedIconButton(
              tooltip: 'Vorlage wählen',
              icon: Icons.bookmarks_outlined,
              onPressed: _pickTemplate,
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          const SizedBox(height: 8),
          // Titel und Beschreibung zusammen in einer abgerundeten Fläche.
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
            decoration: BoxDecoration(
              color: colors.surfaceContainerHighest.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: titleMissing ? colors.error : Colors.transparent,
                width: 1.5,
              ),
            ),
            child: Column(
              children: [
                TextField(
                  controller: _titleController,
                  textCapitalization: TextCapitalization.sentences,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                  onChanged: (_) {
                    if (_showErrors) setState(() {});
                  },
                  decoration: _plainInput(
                    hint: 'Was ist zu tun?',
                    hintStyle: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: colors.onSurfaceVariant.withValues(alpha: 0.5),
                    ),
                  ),
                ),
                Divider(
                  height: 1,
                  color: colors.outlineVariant.withValues(alpha: 0.6),
                ),
                TextField(
                  controller: _descriptionController,
                  textCapitalization: TextCapitalization.sentences,
                  minLines: 1,
                  maxLines: 4,
                  style: theme.textTheme.bodyLarge,
                  decoration: _plainInput(
                    hint: 'Beschreibung hinzufügen',
                    icon: Icons.notes_rounded,
                    iconColor: colors.onSurfaceVariant,
                    hintStyle: theme.textTheme.bodyLarge?.copyWith(
                      color: colors.onSurfaceVariant.withValues(alpha: 0.6),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (titleMissing)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
              child: Text(
                'Bitte einen Titel eingeben',
                style: theme.textTheme.bodySmall?.copyWith(color: colors.error),
              ),
            ),
          if (_isReturn) ...[
            sectionLabel('Kommentar zur Rückgabe'),
            TextField(
              controller: _commentController,
              textCapitalization: TextCapitalization.sentences,
              minLines: 2,
              maxLines: 4,
              decoration: const InputDecoration(
                hintText: 'Was fehlt noch? (optional)',
                border: OutlineInputBorder(),
              ),
            ),
          ],
          sectionLabel('Zuweisung'),
          Card(
            margin: EdgeInsets.zero,
            child: ListTile(
              leading: Icon(
                _assigneeId == null
                    ? Icons.groups_outlined
                    : Icons.person_outline,
              ),
              title: Text(_store.nameOf(_assigneeId)),
              subtitle: Text(
                _assigneeId == null
                    ? 'Steht unter „offen“, bis jemand annimmt'
                    : 'Steht direkt unter „angenommen“',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: _pickAssignee,
            ),
          ),
          const SizedBox(height: 20),
          PillSelector<TaskRepeat>(
            values: TaskRepeat.values,
            value: _repeat,
            labelOf: (r) => r.label,
            onChanged: (r) => setState(() => _repeat = r),
          ),
          const SizedBox(height: 12),
          Card(
            margin: EdgeInsets.zero,
            shape: dayMissing || deadlinePassed
                ? RoundedRectangleBorder(
                    side: BorderSide(color: colors.error),
                    borderRadius: BorderRadius.circular(12),
                  )
                : null,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.calendar_month_outlined),
                  title: Text(
                    _repeat == TaskRepeat.once ? 'Deadline' : 'Termin',
                  ),
                  subtitle: Text(
                    dayMissing ? 'Bitte einen Tag wählen' : _dateHint,
                    style: dayMissing ? TextStyle(color: colors.error) : null,
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _pickDay,
                ),
                const Divider(height: 1),
                SwitchListTile(
                  secondary: const Icon(Icons.schedule_outlined),
                  title: const Text('Uhrzeit'),
                  subtitle: _timeOn ? null : const Text('Bis Ende des Tages'),
                  value: _timeOn,
                  onChanged: _toggleTime,
                ),
                if (_timeOn && _time != null)
                  ListTile(
                    contentPadding: const EdgeInsets.only(left: 72, right: 16),
                    title: Text(formatTime(_time!.hour, _time!.minute)),
                    trailing: const Icon(Icons.edit_outlined, size: 20),
                    onTap: _pickTime,
                  ),
              ],
            ),
          ),
          if (deadlinePassed)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
              child: Text(
                'Die Deadline liegt in der Vergangenheit',
                style: theme.textTheme.bodySmall?.copyWith(color: colors.error),
              ),
            ),
        ],
      ),
      // Fest unten: Belohnung und Stern in einer Reihe, darunter Erstellen.
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_showErrors && _rewardCents <= 0)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    'Die Belohnung muss größer als 0 € sein',
                    style: TextStyle(color: colors.error),
                  ),
                ),
              Row(
                children: [
                  Expanded(
                    // Auf schmalen Bildschirmen etwas kleiner statt Überlauf.
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: RewardStepper(
                        cents: _rewardCents,
                        onChanged: (v) => setState(() => _rewardCents = v),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  FloatingActionButton(
                    heroTag: null,
                    tooltip: isFavorite
                        ? 'Aus den Vorlagen entfernen'
                        : 'Als Vorlage speichern',
                    onPressed: _isTogglingFavorite || _isSaving
                        ? null
                        : _toggleFavorite,
                    child: Icon(
                      isFavorite
                          ? Icons.star_rounded
                          : Icons.star_border_rounded,
                      color: isFavorite ? Colors.amber : null,
                      size: 30,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _isSaving || _isTogglingFavorite ? null : _save,
                icon: Icon(
                  _isReturn ? Icons.undo_rounded : Icons.check_rounded,
                ),
                label: Text(
                  _isReturn
                      ? 'Aufgabe zurückgeben'
                      : _isEdit
                      ? 'Änderungen speichern'
                      : 'Aufgabe erstellen',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
