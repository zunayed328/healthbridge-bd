import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MedicineCartItem {
  final String id;
  final String name;
  final double unitPrice;
  final int quantity;

  const MedicineCartItem({
    required this.id,
    required this.name,
    required this.unitPrice,
    required this.quantity,
  });

  double get total => unitPrice * quantity;

  MedicineCartItem copyWith({int? quantity}) => MedicineCartItem(
        id: id,
        name: name,
        unitPrice: unitPrice,
        quantity: quantity ?? this.quantity,
      );

  Map<String, Object> toJson() => {
        'id': id,
        'name': name,
        'unit_price': unitPrice,
        'quantity': quantity,
      };

  factory MedicineCartItem.fromJson(Map<String, dynamic> json) =>
      MedicineCartItem(
        id: json['id']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        unitPrice: (json['unit_price'] as num).toDouble(),
        quantity: (json['quantity'] as num).toInt(),
      );
}

class MedicineCartService extends ChangeNotifier {
  static const _cartKey = 'medicine_cart';
  final List<MedicineCartItem> _items = [];

  List<MedicineCartItem> get items => List.unmodifiable(_items);
  int get itemCount => _items.fold(0, (total, item) => total + item.quantity);
  double get total => _items.fold(0, (sum, item) => sum + item.total);

  Future<void> load() async {
    final preferences = await SharedPreferences.getInstance();
    final saved = preferences.getString(_cartKey);
    if (saved == null) return;
    final decoded = jsonDecode(saved);
    if (decoded is! List) {
      throw const FormatException('Saved medicine cart is not a list');
    }
    _items
      ..clear()
      ..addAll(
        decoded
            .whereType<Map<String, dynamic>>()
            .map(MedicineCartItem.fromJson),
      );
    notifyListeners();
  }

  Future<void> add({
    required String id,
    required String name,
    required double unitPrice,
  }) async {
    if (id.isEmpty ||
        name.trim().isEmpty ||
        !unitPrice.isFinite ||
        unitPrice <= 0) {
      throw ArgumentError('A medicine with a valid price is required');
    }
    final index = _items.indexWhere((item) => item.id == id);
    if (index == -1) {
      _items.add(MedicineCartItem(
        id: id,
        name: name,
        unitPrice: unitPrice,
        quantity: 1,
      ));
    } else {
      _items[index] =
          _items[index].copyWith(quantity: _items[index].quantity + 1);
    }
    await _save();
  }

  Future<void> setQuantity(String id, int quantity) async {
    final index = _items.indexWhere((item) => item.id == id);
    if (index == -1) return;
    if (quantity <= 0) {
      _items.removeAt(index);
    } else {
      _items[index] = _items[index].copyWith(quantity: quantity);
    }
    await _save();
  }

  Future<void> clear() async {
    _items.clear();
    await _save();
  }

  Future<void> _save() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(
      _cartKey,
      jsonEncode(_items.map((item) => item.toJson()).toList()),
    );
    notifyListeners();
  }
}

final medicineCartService = MedicineCartService();
