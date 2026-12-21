import 'package:flutter/material.dart';
import 'package:informatik_projekt/services/api_service.dart';

class AddShoppingListDialog extends StatefulWidget {
  final VoidCallback? onSuccess;

  const AddShoppingListDialog({super.key, required this.onSuccess});

  @override
  State<StatefulWidget> createState() => _AddShoppingListDialogState();
}

class _AddShoppingListDialogState extends State<AddShoppingListDialog> {
  final ApiService apiService = ApiService();
  final TextEditingController nameController = TextEditingController();
  Future<bool>? shoppingListFuture;

  @override
  void initState() {
    super.initState();
    nameController.addListener(onInputChange);
  }

  @override
  void dispose() {
    nameController.removeListener(onInputChange);
    nameController.dispose();
    super.dispose();
  }

  void onInputChange() {
    setState(() {});
  }

  void onPressed() async {
    try {
      setState(() {
        shoppingListFuture = apiService.addShoppingList(nameController.text);
      });

      bool? flag = await shoppingListFuture;

      if (flag == true) {
        widget.onSuccess?.call();

        if (mounted) {
          Navigator.maybePop(context);
        }
      }
    } on Exception catch (_) {
      // errors are displayed via UI
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder(
      future: shoppingListFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.none) {
          return AlertDialog(
            title: const Text('Liste hinzufügen'),
            content: TextField(
              controller: nameController,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                hintText: "Name",
              ),
            ),
            actionsAlignment: MainAxisAlignment.center,
            actions: [
              TextButton(
                style: TextButton.styleFrom(
                  textStyle: Theme.of(context).textTheme.labelLarge,
                ),
                onPressed: () {
                  Navigator.of(context).maybePop();
                },
                child: const Text('Abbrechen'),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  textStyle: Theme.of(context).textTheme.labelLarge,
                ),
                onPressed: nameController.text.isNotEmpty ? onPressed : null,
                child: const Text('Hinzufügen'),
              ),
            ],
          );
        } else if (snapshot.connectionState == ConnectionState.done &&
            (snapshot.hasError || !(snapshot.data!))) {
          return AlertDialog(
            content: Padding(
              padding: EdgeInsetsGeometry.all(16),
              child: Column(
                spacing: 32,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.error, size: 48),
                  Text(
                    'Ein unerwarteter Fehler ist aufgetreten. Die Einkaufsliste konnte nicht hinzugefügt werden.',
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
