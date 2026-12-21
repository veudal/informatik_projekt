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
