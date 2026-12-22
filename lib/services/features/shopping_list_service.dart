import 'dart:convert';
import 'dart:io';

import 'package:informatik_projekt/models/shopping_list_preview.dart';
import 'package:informatik_projekt/models/shopping_list.dart';
import 'package:informatik_projekt/services/api_service_base.dart';
import 'package:uuid/uuid.dart';

mixin ShoppingListService on ApiServiceBase {
  Future<List<ShoppingListPreview>> getShoppingListPreviews() {
    return get('/family/shopping-list/get-previews').then((response) {
      List<dynamic> list = jsonDecode(response.body)['previews'] as List<dynamic>;

      List<ShoppingListPreview> previews = list.map((element) {
        return ShoppingListPreview.fromJson(element);
      }).toList();

      return previews;
    });
  }

  Future<ShoppingList> getShoppingList(UuidValue shoppingListId) {
    return get('/family/shopping-list/get/${shoppingListId.toString()}')
        .then((response) {
          return ShoppingList.fromJson(jsonDecode(response.body));
        });
  }

  Future<bool> addShoppingList(String name) {
    return post('/family/shopping-list/add', body: {'name': name}).then((_) {
      return true;
    });
  }

  Future<bool> changeShoppingListName(UuidValue id, String name) {
    return post(
      '/family/shopping-list/change-name',
      body: {'id': id.toString(), 'name': name},
    ).then((response) {
      return true;
    });
  }

  Future<void> deleteShoppingList(UuidValue id) {
    return post('/family/shopping-list/delete', body: {'id': id.toString()});
  }

  Future<bool> addShoppingListEntry(
    UuidValue shoppingListId,
    String name,
    int priceCents,
    int amount,
  ) {
    return post(
      '/family/shopping-list/entry/add',
      body: {
        'shoppingListId': shoppingListId.toString(),
        'name': name,
        'priceCents': priceCents,
        'amount': amount,
      },
    ).then((_) {
      return true;
    });
  }

  Future<bool> editShoppingListEntry(
    UuidValue id,
    String name,
    int priceCents,
    int amount,
  ) {
    return post(
      '/family/shopping-list/entry/edit',
      body: {
        'id': id.toString(),
        'name': name,
        'priceCents': priceCents,
        'amount': amount,
      },
    ).then((_) {
      return true;
    });
  }

  Future<void> deleteShoppingListEntry(UuidValue id) {
    return post(
      '/family/shopping-list/entry/delete',
      body: {'id': id.toString()},
    );
  }
}
