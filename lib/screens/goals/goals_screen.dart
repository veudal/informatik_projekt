import 'package:flutter/material.dart';

import '../../models/family.dart';
import '../../models/goal.dart';
import '../../services/api_service.dart';
import 'goal_details_screen.dart';

class SavingsScreen extends StatefulWidget {
  const SavingsScreen({super.key});

  @override
  State<SavingsScreen> createState() => _SavingsScreenState();
}

class _SavingsScreenState extends State<SavingsScreen> {
  final ApiService _apiService = ApiService();

  bool _isLoading = true;
  String? _error;
  Family? _family;
  List<Goal> _goals = [];

  /// User-ID -> Name der Familienmitglieder (für die Teilnehmerauswahl).
  Map<String, String> _memberNames = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final family = await _apiService.getFamily();
      var goals = <Goal>[];
      var memberNames = <String, String>{};
      if (family != null) {
        final results = await Future.wait([
          _apiService.getGoalsForFamily(family.id),
          _apiService.getFamilyMemberNames(family.id),
        ]);
        goals = results[0] as List<Goal>;
        memberNames = results[1] as Map<String, String>;
        goals.sort((a, b) {
          final aDate = a.createdAt ?? DateTime(0);
          final bDate = b.createdAt ?? DateTime(0);
          return aDate.compareTo(bDate);
        });
      }
      if (!mounted) return;
      setState(() {
        _family = family;
        _goals = goals;
        _memberNames = memberNames;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  String _formatEuro(int cents) =>
      '${(cents / 100).toStringAsFixed(2).replaceAll('.', ',')} €';

  String _formatDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}.'
      '${date.month.toString().padLeft(2, '0')}.${date.year}';

  int? _parseAmountCents(String input) {
    final euroAmount = double.tryParse(input.trim().replaceAll(',', '.'));
    if (euroAmount == null || euroAmount <= 0) return null;
    return (euroAmount * 100).round();
  }

  void _showSnack(String message, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: error ? Colors.red : Colors.green,
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Dialog: neues Ziel anlegen
  // ---------------------------------------------------------------------------
  void _showAddGoalDialog() {
    final family = _family;
    if (family == null) return;

    final formKey = GlobalKey<FormState>();
    final nameController = TextEditingController();
    final amountController = TextEditingController();
    DateTime? deadline;
    final selectedParticipants = <String>{};

    showDialog(
      context: context,
      builder: (dialogContext) {
        bool isSubmitting = false;
        return StatefulBuilder(
          builder: (dialogContext, setStateDialog) {
            Future<void> pickDate() async {
              final now = DateTime.now();
              final picked = await showDatePicker(
                context: dialogContext,
                initialDate: deadline ?? now.add(const Duration(days: 30)),
                firstDate: DateTime(now.year, now.month, now.day),
                lastDate: DateTime(now.year + 20),
              );
              if (picked != null) setStateDialog(() => deadline = picked);
            }

            Future<void> submit() async {
              if (!formKey.currentState!.validate()) return;
              setStateDialog(() => isSubmitting = true);
              try {
                final goal = await _apiService.createGoal(
                  familyId: family.id,
                  name: nameController.text.trim(),
                  targetCents: _parseAmountCents(amountController.text)!,
                  deadline: deadline,
                  participantIds: selectedParticipants.toList(),
                );
                if (dialogContext.mounted) Navigator.pop(dialogContext);
                if (!mounted) return;
                // Neues Ziel direkt in der Liste anzeigen
                setState(() => _goals = [..._goals, goal]);
                _showSnack('Ziel „${goal.name}“ erstellt');
              } catch (e) {
                setStateDialog(() => isSubmitting = false);
                _showSnack('Fehler: $e', error: true);
              }
            }

            return AlertDialog(
              title: const Text('Neues Ziel'),
              content: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextFormField(
                        controller: nameController,
                        decoration: const InputDecoration(
                          labelText: 'Name des Ziels',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.flag_outlined),
                        ),
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                            ? 'Bitte einen Namen eingeben'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: amountController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Betrag in €',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.euro),
                        ),
                        validator: (value) =>
                            _parseAmountCents(value ?? '') == null
                            ? 'Bitte einen gültigen Betrag eingeben'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: pickDate,
                        icon: const Icon(Icons.calendar_today),
                        label: Text(
                          deadline == null
                              ? 'Datum wählen'
                              : 'Bis ${_formatDate(deadline!)}',
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Familienteilnehmer',
                        style: TextStyle(fontWeight: FontWeight.w500),
                      ),
                      const SizedBox(height: 8),
                      if (_memberNames.isEmpty)
                        const Text('Keine Familienmitglieder gefunden.')
                      else
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: _memberNames.entries.map((member) {
                            final selected = selectedParticipants.contains(
                              member.key,
                            );
                            return FilterChip(
                              label: Text(
                                member.value.isEmpty
                                    ? 'Unbenannt'
                                    : member.value,
                              ),
                              selected: selected,
                              onSelected: (value) => setStateDialog(() {
                                if (value) {
                                  selectedParticipants.add(member.key);
                                } else {
                                  selectedParticipants.remove(member.key);
                                }
                              }),
                            );
                          }).toList(),
                        ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Abbrechen'),
                ),
                ElevatedButton(
                  onPressed: isSubmitting ? null : submit,
                  child: isSubmitting
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Erstellen'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _openGoal(Goal goal) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => GoalDetailsScreen(goal: goal)),
    ).then((_) {
      if (mounted) _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final open = _goalsIn(GoalState.open);
    final done = _goalsIn(GoalState.done);
    final expired = _goalsIn(GoalState.expired);
    final showTabs = !_isLoading && _error == null && _family != null;

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Ziele'),
          bottom: showTabs
              ? TabBar(
                  tabs: [
                    Tab(text: 'Offen (${open.length})'),
                    Tab(text: 'Erledigt (${done.length})'),
                    Tab(text: 'Abgelaufen (${expired.length})'),
                  ],
                )
              : null,
        ),
        floatingActionButton: _family == null
            ? null
            : FloatingActionButton.extended(
                onPressed: _showAddGoalDialog,
                icon: const Icon(Icons.add),
                label: const Text('Hinzufügen'),
              ),
        body: showTabs
            ? TabBarView(
                children: [
                  _buildGoalList(open, GoalState.open),
                  _buildGoalList(done, GoalState.done),
                  _buildGoalList(expired, GoalState.expired),
                ],
              )
            : _buildStatusBody(),
      ),
    );
  }

  List<Goal> _goalsIn(GoalState state) =>
      _goals.where((g) => g.state == state).toList();

  /// Laden, Fehler oder keine Familie (dann ohne Tabs).
  Widget _buildStatusBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text('Ziele konnten nicht geladen werden: $_error'),
        ),
      );
    }
    return const Center(child: Text('Du bist keiner Familie zugeordnet.'));
  }

  Widget _buildGoalList(List<Goal> goals, GoalState state) {
    if (goals.isEmpty) {
      // Noch gar keine Ziele: große Einladung im Tab "Offen"
      final Widget empty = state == GoalState.open && _goals.isEmpty
          ? _EmptyGoals(onCreate: _showAddGoalDialog)
          : _EmptyTab(state: state);
      return RefreshIndicator(
        onRefresh: _load,
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: empty,
            ),
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        // Platz unten, damit der Button die letzte Karte nicht verdeckt
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        itemCount: goals.length,
        separatorBuilder: (_, _) => const SizedBox(height: 16),
        itemBuilder: (context, index) => _buildGoalCard(goals[index]),
      ),
    );
  }

  /// Kurzer Text zur Frist, z. B. "Noch 5 Tage" oder "Abgelaufen am 01.02.2026".
  /// Ziel, dessen Geld gerade abgeholt wird (sperrt weitere Klicks).
  String? _collectingGoalId;

  Future<void> _collectGoal(Goal goal) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Geld abholen?'),
        content: Text(
          '${_formatEuro(goal.currentCents)} aus „${goal.name}“ werden auf '
          'das Familienkonto gebucht. Das kann nicht rückgängig gemacht werden.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Abbrechen'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Abholen'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      _collectingGoalId = goal.id;
    });
    try {
      await _apiService.collectGoal(goal.id);
      _showSnack(
        '${_formatEuro(goal.currentCents)} auf das Familienkonto gebucht',
      );
      await _load();
    } catch (e) {
      _showSnack('$e', error: true);
    } finally {
      if (mounted) {
        setState(() {
          _collectingGoalId = null;
        });
      }
    }
  }

  String? _deadlineText(Goal goal) {
    final d = goal.deadline;
    if (d == null) return null;
    switch (goal.state) {
      case GoalState.done:
        return 'Frist: ${_formatDate(d)}';
      case GoalState.expired:
        return 'Abgelaufen am ${_formatDate(d)}';
      case GoalState.open:
        final now = DateTime.now();
        final days = DateTime(
          d.year,
          d.month,
          d.day,
        ).difference(DateTime(now.year, now.month, now.day)).inDays;
        if (days == 0) return 'Endet heute';
        if (days == 1) return 'Noch 1 Tag';
        return 'Noch $days Tage · bis ${_formatDate(d)}';
    }
  }

  Widget _buildGoalCard(Goal goal) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    // Alle Tabs sehen gleich aus – der Tab selbst zeigt den Status.
    final Color accent = colors.primary;
    const IconData icon = Icons.savings_outlined;
    final percent = (goal.progress * 100).round();
    final deadlineText = _deadlineText(goal);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openGoal(goal),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 16, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: accent.withValues(alpha: 0.12),
                    child: Icon(icon, color: accent),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          goal.name.isEmpty ? 'Unbenanntes Ziel' : goal.name,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (deadlineText != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            deadlineText,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right),
                ],
              ),
              const SizedBox(height: 20),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: goal.progress,
                  minHeight: 16,
                  color: accent,
                  backgroundColor: accent.withValues(alpha: 0.15),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${_formatEuro(goal.currentCents)} von '
                      '${_formatEuro(goal.targetCents)}',
                      style: theme.textTheme.bodyLarge,
                    ),
                  ),
                  Text(
                    '$percent %',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: accent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              if (goal.canCollect) ...[
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _collectingGoalId == null
                        ? () => _collectGoal(goal)
                        : null,
                    icon: _collectingGoalId == goal.id
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.account_balance_wallet_outlined),
                    label: Text(
                      'Geld abholen (${_formatEuro(goal.currentCents)})',
                    ),
                  ),
                ),
              ] else if (goal.isCollected || goal.isRefunded) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Icon(
                      Icons.check_rounded,
                      size: 18,
                      color: colors.onSurfaceVariant,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        goal.isCollected
                            ? 'Auf das Familienkonto abgeholt'
                            : 'An die Einzahler zurückgezahlt',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Leerer Tab "Erledigt"/"Abgelaufen" bzw. "Offen", wenn es nur andere Ziele gibt.
class _EmptyTab extends StatelessWidget {
  const _EmptyTab({required this.state});

  final GoalState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (IconData icon, String text) = switch (state) {
      GoalState.open => (Icons.flag_outlined, 'Keine offenen Ziele.'),
      GoalState.done => (
        Icons.emoji_events_outlined,
        'Noch keine Ziele erreicht.',
      ),
      GoalState.expired => (
        Icons.timer_off_outlined,
        'Keine abgelaufenen Ziele.',
      ),
    };
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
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
    );
  }
}

class _EmptyGoals extends StatelessWidget {
  const _EmptyGoals({required this.onCreate});

  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, 24 * (1 - t)),
          child: child,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Layered icon circles
            Container(
              width: 160,
              height: 160,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colors.primaryContainer.withValues(alpha: 0.35),
              ),
              child: Container(
                width: 112,
                height: 112,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colors.primaryContainer,
                ),
                child: Icon(
                  Icons.flag_rounded,
                  size: 56,
                  color: colors.onPrimaryContainer,
                ),
              ),
            ),
            const SizedBox(height: 32),
            Text(
              'Noch keine Ziele',
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Leg dein erstes Ziel an und verfolge Schritt für Schritt deinen Fortschritt.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: colors.onSurfaceVariant,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 32),
            FilledButton.icon(
              onPressed: onCreate,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Erstes Ziel anlegen'),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 16,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
