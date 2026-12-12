import 'package:cloud_firestore/cloud_firestore.dart';

class FoodItem {
  const FoodItem({
    required this.id,
    required this.name,
    required this.restaurant,
    required this.category,
    required this.description,
    required this.price,
    this.imageUrl = '',
    this.available = true,
  });

  final String id;
  final String name;
  final String restaurant;
  final String category;
  final String description;
  final double price;
  final String imageUrl;
  final bool available;

  factory FoodItem.fromDocument(
    QueryDocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data();
    return FoodItem(
      id: document.id,
      name: data['name'] as String? ?? '',
      restaurant: data['restaurant'] as String? ?? '',
      category: data['category'] as String? ?? 'Other',
      description: data['description'] as String? ?? '',
      price: (data['price'] as num?)?.toDouble() ?? 0,
      imageUrl: data['imageUrl'] as String? ?? '',
      available: data['available'] as bool? ?? true,
    );
  }

  Map<String, Object?> toMap() => {
    'name': name.trim(),
    'restaurant': restaurant,
    'category': category,
    'description': description.trim(),
    'price': price,
    'imageUrl': imageUrl.trim(),
    'available': available,
  };
}

class CartEntry {
  const CartEntry({required this.food, required this.quantity});

  final FoodItem food;
  final int quantity;

  double get total => food.price * quantity;

  CartEntry withQuantity(int value) => CartEntry(food: food, quantity: value);
}

class OrderLine {
  const OrderLine({
    required this.foodId,
    required this.name,
    required this.quantity,
    required this.unitPrice,
  });

  final String foodId;
  final String name;
  final int quantity;
  final double unitPrice;

  double get total => unitPrice * quantity;

  factory OrderLine.fromMap(Map<String, dynamic> data) => OrderLine(
    foodId: data['foodId'] as String? ?? '',
    name: data['name'] as String? ?? 'Item',
    quantity: (data['quantity'] as num?)?.toInt() ?? 1,
    unitPrice: (data['unitPrice'] as num?)?.toDouble() ?? 0,
  );

  Map<String, Object?> toMap() => {
    'foodId': foodId,
    'name': name,
    'quantity': quantity,
    'unitPrice': unitPrice,
  };
}

class DineOrder {
  const DineOrder({
    required this.id,
    required this.customerId,
    required this.customerName,
    required this.customerEmail,
    required this.items,
    required this.restaurant,
    required this.paymentMethod,
    required this.status,
    required this.total,
    required this.createdAt,
  });

  final String id;
  final String customerId;
  final String customerName;
  final String customerEmail;
  final List<OrderLine> items;
  final String restaurant;
  final String paymentMethod;
  final String status;
  final double total;
  final DateTime? createdAt;

  factory DineOrder.fromDocument(
    QueryDocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data();
    final timestamp = data['createdAt'] as Timestamp?;
    return DineOrder(
      id: document.id,
      customerId: data['customerId'] as String? ?? '',
      customerName: data['customerName'] as String? ?? 'Customer',
      customerEmail: data['customerEmail'] as String? ?? '',
      items: ((data['items'] as List<dynamic>?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(OrderLine.fromMap)
          .toList(growable: false),
      restaurant: data['restaurant'] as String? ?? '',
      paymentMethod: data['paymentMethod'] as String? ?? '',
      status: data['status'] as String? ?? 'Pending',
      total: (data['total'] as num?)?.toDouble() ?? 0,
      createdAt: timestamp?.toDate(),
    );
  }
}
