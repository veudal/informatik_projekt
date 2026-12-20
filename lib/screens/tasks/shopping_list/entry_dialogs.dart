import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:informatik_projekt/services/api_service.dart';
import 'package:informatik_projekt/widgets/price_input_field.dart';
import 'package:uuid/uuid.dart';

abstract class AbstractShoppingListEntryDialog extends StatefulWidget {
  final String title;
  final String initalName;
  final int initalPriceCents;
  final int? initalAmount;

  const new({
    super.key,
    required this.title,
    required this.initalName,
    required this.initalPriceCents,
    required this.initalAmount,
  });
}

abstract class AbstractShoppingListEntryDialogState<
  T extends AbstractShoppingListEntryDialog
>
    extends State<T> {
  final ApiService apiService = ApiService();
  late final TextEditingController nameController = TextEditingController(
    text: widget.initalName,
  );
  late final PriceInputFieldController priceController =
      PriceInputFieldController(
        listener: _onInputChange,
        cents: widget.initalPriceCents,
      );
  late final TextEditingController amountController = TextEditingController(
    text: widget.initalAmount?.toString(),
  );
  Future<bool>? future;
  bool canSubmit = false;

  @override
  void initState() {
    super.initState();
    nameController.addListener(_onInputChange);
    amountController.addListener(_onInputChange);
  }

  @override
  void dispose() {
    nameController.removeListener(_onInputChange);
    nameController.dispose();
    amountController.removeListener(_onInputChange);
    amountController.dispose();
    super.dispose();
  }

  void _onInputChange() {
    setState(() {
      canSubmit =
          nameController.text.isNotEmpty &&
          (priceController.cents > 0) &&
          (int.tryParse(amountController.text) ?? 0) > 0;
    });
  }

  Future<bool> buildFuture(String name, int priceCents, int amount);

  void _submit() async {
    String name = nameController.text;
    int priceCents = priceController.cents;
    int amount = int.tryParse(amountController.text) ?? 0;

    setState(() {
      future = buildFuture(name, priceCents, amount);
    });

    try {
      bool? flag = await future;

      if (flag == true && mounted) {
        Navigator.maybePop(context, true);
      }
    } finally {}
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.none) {
          return AlertDialog(
            title: Text(widget.title),
            content: Padding(
              padding: EdgeInsetsGeometry.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                spacing: 32,
                children: [
                  TextField(
                    controller: nameController,
                    decoration: InputDecoration(
                      labelText: 'Name',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(),
                      ),
                    ),
                  ),
                  PriceInputField(
                    controller: priceController,
                    decoration: InputDecoration(
                      labelText: 'Preis',
                      hintText: '0,00€',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(),
                      ),
                    ),
                  ),
                  TextField(
                    controller: amountController,
                    decoration: InputDecoration(
                      labelText: 'Anzahl',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(),
                      ),
                    ),
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  ),
                ],
              ),
            ),
            actionsAlignment: MainAxisAlignment.center,
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.of(context).maybePop();
                },
                child: const Text('Abbrechen'),
              ),
              TextButton(
                onPressed: canSubmit ? _submit : null,
                child: const Text('Bestätigen'),
              ),
            ],
          );
        } else if (snapshot.hasError) {
          return AlertDialog(
            content: Padding(
              padding: EdgeInsetsGeometry.all(16),
              child: Column(
                spacing: 32,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.error, size: 48),
                  Text(
                    'Ein unerwarteter Fehler ist aufgetreten. Die Anfrage konnte nicht erfüllt werden',
                  ),
                ],
              ),
            ),
          );
        } else {
          return AlertDialog(
            content: SizedBox(
              width: 128,
              height: 128,
              child: Center(child: CircularProgressIndicator()),
            ),
          );
        }
      },
    );
  }
}

class AddShoppingListEntryDialog extends AbstractShoppingListEntryDialog {
  final UuidValue shoppingListId;

  const new({
    super.key,
    super.title = 'Eintrag hinzufügen',
    super.initalName = '',
    super.initalPriceCents = 0,
    super.initalAmount = 0,
    required this.shoppingListId,
  });

  @override
  State<StatefulWidget> createState() => _AddShoppingListEntryDialogState();
}

class _AddShoppingListEntryDialogState
    extends AbstractShoppingListEntryDialogState<AddShoppingListEntryDialog> {
  @override
  Future<bool> buildFuture(String name, int priceCents, int amount) {
    return apiService.addShoppingListEntry(
      widget.shoppingListId,
      name,
      priceCents,
      amount,
    );
  }
}

class EditShoppingListEntryDialog extends AbstractShoppingListEntryDialog {
  final UuidValue entryId;

  const new({
    super.key,
    super.title = 'Eintrag bearbeiten',
    required this.entryId,
    required super.initalName,
    required super.initalPriceCents,
    required super.initalAmount,
  });

  @override
  State<StatefulWidget> createState() => _EditShoppingListEntryDialogState();
}

class _EditShoppingListEntryDialogState
    extends AbstractShoppingListEntryDialogState<EditShoppingListEntryDialog> {

  @override
  Future<bool> buildFuture(String name, int priceCents, int amount) {
    return apiService.editShoppingListEntry(
      widget.entryId,
      name,
      priceCents,
      amount,
    );
  }
}
