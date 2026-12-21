import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../utils/format.dart';

/// Betrag mit Minus/Plus in 50-ct-Schritten; ein Tipp auf den Betrag
/// öffnet ein Eingabefeld für einen beliebigen Betrag.
class RewardStepper extends StatelessWidget {
  const RewardStepper({
    super.key,
    required this.cents,
    required this.onChanged,
  });

  static const _step = 50;
  static const _maxCents = 100000;

  final int cents;
  final ValueChanged<int> onChanged;

  Future<void> _enterAmount(BuildContext context) async {
    final controller = TextEditingController(
      text: (cents / 100).toStringAsFixed(2).replaceAll('.', ','),
    );
    final result = await showDialog<int>(
      context: context,
      builder: (dialogContext) {
        void submit() {
          final value = double.tryParse(
            controller.text.trim().replaceAll(',', '.'),
          );
          if (value == null || value < 0) return;
          Navigator.pop(dialogContext, (value * 100).round());
        }

        return AlertDialog(
          title: const Text('Belohnung eingeben'),
          content: TextField(
            controller: controller,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            // Nur Ziffern und ein Komma/Punkt mit höchstens zwei Nachkommastellen.
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'^\d*[,.]?\d{0,2}')),
            ],
            decoration: const InputDecoration(suffixText: '€'),
            onSubmitted: (_) => submit(),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Abbrechen'),
            ),
            TextButton(onPressed: submit, child: const Text('OK')),
          ],
        );
      },
    );
    if (result != null) onChanged(result.clamp(0, _maxCents));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    Widget roundButton(IconData icon, VoidCallback? onPressed, String tip) {
      return IconButton.filledTonal(
        tooltip: tip,
        iconSize: 28,
        onPressed: onPressed,
        icon: Icon(icon),
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        roundButton(
          Icons.remove_rounded,
          cents > 0
              ? () => onChanged((cents - _step).clamp(0, _maxCents))
              : null,
          '- 0,50 €',
        ),
        const SizedBox(width: 16),
        InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => _enterAmount(context),
          child: Container(
            constraints: const BoxConstraints(minWidth: 140),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: colors.primaryContainer.withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              formatEuro(cents),
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: colors.onPrimaryContainer,
              ),
            ),
          ),
        ),
        const SizedBox(width: 16),
        roundButton(
          Icons.add_rounded,
          cents < _maxCents
              ? () => onChanged((cents + _step).clamp(0, _maxCents))
              : null,
          '+ 0,50 €',
        ),
      ],
    );
  }
}
