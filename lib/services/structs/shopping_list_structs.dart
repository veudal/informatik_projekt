import 'package:uuid/uuid.dart';

class ShoppingListPreview {
  final UuidValue id;
  final String name;
  final int entryCount;

  new({required this.id, required this.name, required this.entryCount});

  factory ShoppingListPreview.fromJson(dynamic json) {
    return ShoppingListPreview(
      id: UuidValue.fromString(json['id'] as String),
      name: json['name'] as String,
      entryCount: json['entry_count'] as int,
    );
  }
}

class ShoppingListEntry {
  final UuidValue id;
  final String name;
  final int priceCents;
  final int amount;

  new({
    required this.id,
    required this.name,
    required this.priceCents,
    required this.amount,
  });

  factory ShoppingListEntry.fromJson(dynamic json) {
    return ShoppingListEntry(
      id: UuidValue.fromString(json['id'] as String),
      name: json['name'] as String,
      priceCents: json['price_cents'] as int,
      amount: json['amount'] as int,
    );
  }
}

class ShoppingList {
  final String name;
  final List<ShoppingListEntry> entries;

  new({required this.name, required this.entries});

  factory ShoppingList.fromJson(dynamic json) {
    return ShoppingList(
      name: json['name'] as String,
      entries: (json['entries'] as Iterable<dynamic>).map((element) {
        return ShoppingListEntry.fromJson(element);
      }).toList(),
    );
  }
}
