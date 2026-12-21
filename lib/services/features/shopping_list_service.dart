import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:informatik_projekt/models/shopping_list_preview.dart';
import 'package:informatik_projekt/models/shopping_list.dart';
import 'package:informatik_projekt/services/api_service_base.dart';
import 'package:uuid/uuid.dart';

mixin ShoppingListService on ApiServiceBase {
  Future<List<ShoppingListPreview>> getShoppingListPreviews() {
    return readToken()
        .then((token) {
          return http.get(
            Uri.parse(
              '${ApiServiceBase.baseUrl}/family/shopping-list/get-previews',
            ),
            headers: {'Authorization': 'Bearer $token'},
          );
        })
        .then((response) {
          if (response.statusCode == HttpStatus.ok) {
            dynamic json = jsonDecode(response.body);

            List<dynamic> previews = json['previews'] as List<dynamic>;

            List<ShoppingListPreview> p = previews.map((element) {
              return ShoppingListPreview.fromJson(element);
            }).toList();

            return p;
          } else {
            throw Exception('HTTP Error ${response.statusCode}');
          }
        });
  }

  Future<ShoppingList> getShoppingList(UuidValue shoppingListId) {
    return readToken()
        .then((token) {
          return http.get(
            Uri.parse(
              '${ApiServiceBase.baseUrl}/family/shopping-list/get/${shoppingListId.toString()}',
            ),
            headers: {'Authorization': 'Bearer $token'},
          );
        })
        .then((response) {
          if (response.statusCode == HttpStatus.ok) {
            return ShoppingList.fromJson(jsonDecode(response.body));
          } else {
            throw Exception('HTTP Error ${response.statusCode}');
          }
        });
  }

  Future<bool> addShoppingList(String name) {
    return readToken()
        .then((token) {
          return http.post(
            Uri.parse('${ApiServiceBase.baseUrl}/family/shopping-list/add'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({'name': name}),
          );
        })
        .then((response) {
          return response.statusCode == HttpStatus.ok;
        });
  }

  Future<bool> changeShoppingListName(UuidValue id, String name) {
    return readToken()
        .then((token) {
          return http.post(
            Uri.parse(
              '${ApiServiceBase.baseUrl}/family/shopping-list/change-name',
            ),
            headers: {
              // Your deletion logic goes here.
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({'id': id.toString(), 'name': name}),
          );
        })
        .then((response) {
          return response.statusCode == HttpStatus.ok;
        });
  }

  Future<void> deleteShoppingList(UuidValue id) {
    return readToken()
        .then((token) {
          return http.post(
            Uri.parse('${ApiServiceBase.baseUrl}/family/shopping-list/delete'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({'id': id.toString()}),
          );
        })
        .then((_) {});
  }

  Future<bool> addShoppingListEntry(
    UuidValue shoppingListId,
    String name,
    int priceCents,
    int amount,
  ) {
    return readToken()
        .then((token) {
          return http.post(
            Uri.parse(
              '${ApiServiceBase.baseUrl}/family/shopping-list/entry/add',
            ),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({
              'shoppingListId': shoppingListId.toString(),
              'name': name,
              'priceCents': priceCents,
              'amount': amount,
            }),
          );
        })
        .then((response) {
          if (response.statusCode != HttpStatus.ok) {
            throw Exception('HTTP Error: ${response.statusCode}');
          }

          return true;
        });
  }

  Future<bool> editShoppingListEntry(
    UuidValue id,
    String name,
    int priceCents,
    int amount,
  ) {
    return readToken()
        .then((token) {
          return http.post(
            Uri.parse(
              '${ApiServiceBase.baseUrl}/family/shopping-list/entry/edit',
            ),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({
              'id': id.toString(),
              'name': name,
              'priceCents': priceCents,
              'amount': amount,
            }),
          );
        })
        .then((response) {
          if (response.statusCode != HttpStatus.ok) {
            throw Exception('HTTP Error: ${response.statusCode}');
          }

          return true;
        });
  }

  Future<void> deleteShoppingListEntry(UuidValue id) {
    return readToken()
        .then((token) {
          return http.post(
            Uri.parse(
              '${ApiServiceBase.baseUrl}/family/shopping-list/entry/delete',
            ),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({'id': id.toString()}),
          );
        })
        .then((_) {});
  }
}
