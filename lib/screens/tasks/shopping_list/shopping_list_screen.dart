import 'dart:async';

import 'package:flutter/material.dart';
import 'package:informatik_projekt/screens/tasks/shopping_list/entry_dialogs.dart';
import 'package:informatik_projekt/widgets/inline_editable_text_widget.dart';
import 'package:informatik_projekt/services/api_service.dart';
import 'package:informatik_projekt/services/structs/shopping_list_structs.dart';
import 'package:uuid/uuid.dart';

class ShoppingListScreen extends StatefulWidget {
  final UuidValue shoppingListId;

  const new({super.key, required this.shoppingListId});

  @override
  State<StatefulWidget> createState() => _ShoppingListScreenState();
}

class _ShoppingListScreenState extends State<ShoppingListScreen> {
  final ApiService apiService = ApiService();
  late Future<ShoppingList> shoppingListFuture;

  @override
  void initState() {
    super.initState();
    shoppingListFuture = apiService.getShoppingList(widget.shoppingListId);
  }

  void _onPressDelete() async {
    bool? closeScreen = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return AlertDialog(
          content: Padding(
            padding: EdgeInsetsGeometry.all(24),
            child: Text(
              'Bist du dir sicher, dass du diese Liste löschen möchtest?',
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
              onPressed: () async {
                await apiService.deleteShoppingList(widget.shoppingListId);
                if (context.mounted) {
                  Navigator.maybePop(context, true);
                }
              },
              child: const Text('Bestätigen'),
            ),
          ],
        );
      },
    );

    if (closeScreen == true && mounted) {
      Navigator.of(context).maybePop();
    }
  }

  void _showAddEntryDialog() async {
    bool? reload = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AddShoppingListEntryDialog(
          shoppingListId: widget.shoppingListId,
        );
      },
    );

    if (reload == true) {
      _reload();
    }
  }

  void _showEditEntryDialog(
    UuidValue id,
    String name,
    int priceCents,
    int amount,
  ) async {
    bool? reload = await showDialog<bool>(
      context: context,
      builder: (context) {
        return EditShoppingListEntryDialog(
          entryId: id,
          initalName: name,
          initalPriceCents: priceCents,
          initalAmount: amount,
        );
      },
    );

    if (reload == true) {
      _reload();
    }
  }

  void _reload() {
    if (mounted) {
      setState(() {
        shoppingListFuture = apiService.getShoppingList(widget.shoppingListId);
      });
    }
  }

  Future<bool?> _confirmEntryDismiss(DismissDirection direction) async {
    return await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Löschen bestätigen'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Abbrechen'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Bestätigen'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder(
      future: shoppingListFuture,
      builder: (context, snapshot) {
        Widget body;
        String title = '';

        if (snapshot.connectionState != ConnectionState.done) {
          body = Center(child: CircularProgressIndicator());
        } else if (snapshot.hasError) {
          body = Center(
            child: Text(
              'Einkaufsliste konnten nicht geladen werden: ${snapshot.error}',
            ),
          );
        } else {
          ShoppingList shoppingList = snapshot.data!;
          title = shoppingList.name;

          if (shoppingList.entries.isEmpty) {
            body = Center(child: Text('Diese Einkaufsliste ist leer'));
          } else {
            int sum = 0;

            for (var entry in shoppingList.entries) {
              sum += entry.amount * entry.priceCents;
            }

            body = ListView.builder(
              itemCount: shoppingList.entries.length + 1,
              itemBuilder: (context, index) {
                if (index == shoppingList.entries.length) {
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(height: 16),
                      Divider(),
                      Padding(
                        padding: EdgeInsetsGeometry.all(20),
                        child: Text(
                          'Summe: ${(sum / 100.0).toStringAsFixed(2)}€',
                        ),
                      ),
                    ],
                  );
                }

                ShoppingListEntry entry = shoppingList.entries.elementAt(index);

                return Dismissible(
                  key: UniqueKey(),
                  direction: DismissDirection.endToStart,
                  onDismissed: (DismissDirection direction) async {
                    apiService.deleteShoppingListEntry(entry.id).then((_) {
                      _reload();
                    });
                  },
                  confirmDismiss: _confirmEntryDismiss,
                  background: const ColoredBox(
                    color: Colors.red,
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Padding(
                        padding: EdgeInsets.all(16.0),
                        child: Icon(Icons.delete, color: Colors.white),
                      ),
                    ),
                  ),
                  child: ListTile(
                    leading: Icon(Icons.square, size: 16),
                    title: Text(entry.name),
                    subtitle: Text(
                      'Anzahl: ${entry.amount}, Betrag: ${(entry.priceCents.toDouble() / 100.0)}€',
                    ),
                    trailing: Text(
                      '${entry.amount * entry.priceCents.toDouble() / 100.0}€',
                    ),
                    onTap: () {
                      _showEditEntryDialog(
                        entry.id,
                        entry.name,
                        entry.priceCents,
                        entry.amount,
                      );
                    },
                  ),
                );
              },
            );
          }
        }

        return Scaffold(
          appBar: AppBar(
            automaticallyImplyLeading: true,
            title: InlineEditableTextWidget(
              text: title,
              hint: 'Name der Liste eingeben',
              showFallbackText:
                  snapshot.connectionState == ConnectionState.done,
              fallback: 'Unbenannt',
              onSubmit: (name) async {
                try {
                  await apiService.changeShoppingListName(
                    widget.shoppingListId,
                    name,
                  );
                } finally {
                  _reload();
                }
              },
            ),
            actionsPadding: EdgeInsets.only(right: (kToolbarHeight - 48) / 2),
            actions: [
              IconButton(
                onPressed: _onPressDelete,
                icon: Icon(Icons.delete_forever),
              ),
            ],
          ),
          floatingActionButton:
              snapshot.connectionState == ConnectionState.done &&
                  !snapshot.hasError
              ? FloatingActionButton(
                  onPressed: _showAddEntryDialog,
                  child: Icon(Icons.add),
                )
              : null,
          body: body,
        );
      },
    );
  }
}
