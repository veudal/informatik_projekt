import 'package:flutter/material.dart';
import 'package:informatik_projekt/models/shopping_list_preview.dart';
import 'package:informatik_projekt/screens/tasks/shopping_list/add_shopping_list_dialog.dart';
import 'package:informatik_projekt/screens/tasks/shopping_list/shopping_list_screen.dart';
import 'package:informatik_projekt/services/api_service.dart';
import 'package:informatik_projekt/models/shopping_list.dart';
import 'package:uuid/uuid.dart';

class ShoppingListTab extends StatefulWidget {
  const ShoppingListTab({super.key});

  @override
  State<StatefulWidget> createState() => _ShoppingListTabState();
}

class _ShoppingListTabState extends State<ShoppingListTab> {
  final ApiService apiService = ApiService();
  late Future<List<ShoppingListPreview>> previews;

  @override
  void initState() {
    super.initState();
    previews = apiService.getShoppingListPreviews();
  }

  void _showAddListDialog() {
    showDialog<bool>(
      context: context,
      builder: (context) {
        return AddShoppingListDialog(onSuccess: _reloadPreviews);
      },
    );
  }

  void _onInspectShoppingList(UuidValue id) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            ShoppingListScreen(shoppingListId: id),
      ),
    ).then((_) {
      _reloadPreviews();
    });
  }

  void _reloadPreviews() {
    if (mounted) {
      setState(() {
        previews = apiService.getShoppingListPreviews();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder(
      future: previews,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return Center(
            child: Text(
              'Einkaufslisten konnten nicht geladen werden: ${snapshot.error}',
            ),
          );
        }

        List<ShoppingListPreview> previews = snapshot.data!;
        Widget listWidget;

        if (previews.isEmpty) {
          listWidget = Center(
            child: Text('Es sind noch keine Einkaufslisten vorhanden'),
          );
        } else {
          listWidget = Padding(
            padding: EdgeInsetsGeometry.only(top: 12, bottom: 12),
            child: ListView.separated(
              itemCount: previews.length,
              separatorBuilder: (context, index) => SizedBox(height: 12),
              itemBuilder: (context, index) {
                ShoppingListPreview preview = previews.elementAt(index);

                return Padding(
                  padding: EdgeInsetsGeometry.only(left: 12, right: 12),
                  child: Card(
                    child: ListTile(
                      leading: const Icon(Icons.list),
                      title: Text(preview.name),
                      subtitle: Text(
                        preview.entryCount == 1
                            ? '1 Gegenstand'
                            : '${preview.entryCount} Gegenstände',
                      ),
                      trailing: Icon(Icons.chevron_right),
                      onTap: () {
                        _onInspectShoppingList(preview.id);
                      },
                    ),
                  ),
                );
              },
            ),
          );
        }

        return Stack(
          children: [
            listWidget,
            Align(
              alignment: Alignment.bottomRight,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: FloatingActionButton(
                  onPressed: _showAddListDialog,
                  child: Icon(Icons.add),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
