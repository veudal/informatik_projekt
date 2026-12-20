import 'package:currency_text_input_formatter/currency_text_input_formatter.dart';
import 'package:flutter/material.dart';

class PriceInputFieldController {
  int cents;
  VoidCallback? listener;

  PriceInputFieldController({this.cents = 0, this.listener});
}

class PriceInputField extends StatefulWidget {
  final PriceInputFieldController controller;
  final InputDecoration? decoration;

  const PriceInputField({super.key, required this.controller, this.decoration});

  @override
  State<StatefulWidget> createState() => _PriceInputFieldState();
}

class _PriceInputFieldState extends State<PriceInputField> {
  late final CurrencyTextInputFormatter _formatter =
      CurrencyTextInputFormatter.currency(
        locale: 'de',
        symbol: '€',
        decimalDigits: 2,
        maintainCursorPosition: true,
      );

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      initialValue: _formatter.formatDouble(widget.controller.cents / 100.0),
      inputFormatters: [_formatter],
      keyboardType: TextInputType.number,
      textAlign: TextAlign.end,
      decoration: widget.decoration,
      onChanged: (_) {
        widget.controller.cents = (_formatter.getUnformattedValue() * 100)
            .round();
        widget.controller.listener?.call();
      },
    );
  }
}
