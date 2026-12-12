import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'firebase_config.dart';
import 'models.dart';

class DineFlowRepository {
  DineFlowRepository({FirebaseFirestore? database, FirebaseAuth? auth})
    : _database = database ?? firestore,
      _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _database;
  final FirebaseAuth _auth;

  CollectionReference<Map<String, dynamic>> get _foods =>
      _database.collection('foods');
  CollectionReference<Map<String, dynamic>> get _orders =>
      _database.collection('orders');

  Stream<User?> get authStateChanges => _auth.authStateChanges();

  Future<User> signIn({required String email, required String password}) async {
    final credential = await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final user = credential.user;
    if (user == null) throw StateError('Sign in completed without a user.');
    return user;
  }

  Future<User> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final user = credential.user;
    if (user == null) {
      throw StateError('Registration completed without a user.');
    }
    await user.updateDisplayName(name.trim());
    await _database.collection('users').doc(user.uid).set({
      'name': name.trim(),
      'email': user.email,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return user;
  }

  Future<bool> isAdmin(String uid) async {
    final admin = await _database.collection('admins').doc(uid).get();
    return admin.exists;
  }

  Future<void> signOut() => _auth.signOut();

  Future<String> getCustomerName(User user) async {
    final profile = await _database.collection('users').doc(user.uid).get();
    return profile.data()?['name'] as String? ??
        user.displayName ??
        user.email ??
        'Customer';
  }

  Future<void> updateProfile({required User user, required String name}) async {
    await user.updateDisplayName(name.trim());
    await _database.collection('users').doc(user.uid).set({
      'name': name.trim(),
      'email': user.email,
    }, SetOptions(merge: true));
  }

  Stream<bool> watchAdminAccess(String uid) => _database
      .collection('admins')
      .doc(uid)
      .snapshots()
      .map((document) => document.exists);

  Stream<List<FoodItem>> watchFoods() => _foods
      .orderBy('name')
      .snapshots()
      .map((snapshot) => snapshot.docs.map(FoodItem.fromDocument).toList());

  Stream<List<DineOrder>> watchCustomerOrders(String uid) => _orders
      .where('customerId', isEqualTo: uid)
      .snapshots()
      .map(_ordersFromSnapshot);

  Stream<List<DineOrder>> watchAllOrders() =>
      _orders.snapshots().map(_ordersFromSnapshot);

  String newOrderId() => _orders.doc().id;

  List<DineOrder> _ordersFromSnapshot(
    QuerySnapshot<Map<String, dynamic>> snapshot,
  ) {
    final orders = snapshot.docs.map(DineOrder.fromDocument).toList();
    orders.sort(
      (a, b) => (b.createdAt ?? DateTime(1970)).compareTo(
        a.createdAt ?? DateTime(1970),
      ),
    );
    return orders;
  }

  Future<void> saveFood(FoodItem food) async {
    final document = food.id.isEmpty ? _foods.doc() : _foods.doc(food.id);
    await document.set(food.toMap(), SetOptions(merge: true));
  }

  Future<void> deleteFood(String id) => _foods.doc(id).delete();

  Future<void> saveCategory(String category) async {
    await _database.collection('categories').doc(category).set({
      'name': category,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<List<String>> getCategories() async {
    final snapshot = await _database
        .collection('categories')
        .orderBy('name')
        .get();
    return snapshot.docs
        .map((document) => document.data()['name'] as String? ?? document.id)
        .toList();
  }

  Future<void> deleteCategory(String category) async {
    final foods = await _foods
        .where('category', isEqualTo: category)
        .limit(1)
        .get();
    if (foods.docs.isNotEmpty) {
      throw StateError(
        'Remove or recategorize menu items before deleting this category.',
      );
    }
    await _database.collection('categories').doc(category).delete();
  }

  Future<void> placeOrder({
    required String orderId,
    required List<CartEntry> entries,
    required String restaurant,
    required String paymentMethod,
    required String customerName,
  }) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('Sign in before placing an order.');
    }
    if (entries.isEmpty) {
      throw StateError('Your cart is empty.');
    }
    final total = entries.fold<double>(
      0,
      (amount, entry) => amount + entry.total,
    );
    await _orders.doc(orderId).set({
      'customerId': user.uid,
      'customerName': customerName.trim(),
      'customerEmail': user.email ?? '',
      'items': entries
          .map(
            (entry) => {
              'foodId': entry.food.id,
              'name': entry.food.name,
              'quantity': entry.quantity,
              'unitPrice': entry.food.price,
            },
          )
          .toList(),
      'restaurant': restaurant,
      'paymentMethod': paymentMethod,
      'paymentStatus': 'Unpaid',
      'status': 'Pending',
      'total': total,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> updateOrderStatus(String id, String status) async {
    await _orders.doc(id).update({
      'status': status,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> updateCustomerOrder({
    required String id,
    required List<int> quantities,
    required String paymentMethod,
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('Sign in before editing an order.');
    if (!['Cash', 'Card', 'E-wallet'].contains(paymentMethod)) {
      throw StateError('Choose a valid payment method.');
    }

    final document = await _orders.doc(id).get();
    final data = document.data();
    if (data == null || data['customerId'] != user.uid) {
      throw StateError('This order is not available to your account.');
    }
    if (data['status'] != 'Pending') {
      throw StateError('Only pending orders can be edited.');
    }

    final storedItems = (data['items'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    if (storedItems.length != quantities.length ||
        quantities.any((quantity) => quantity < 0)) {
      throw StateError('The order items could not be updated.');
    }

    final items = <Map<String, dynamic>>[];
    var total = 0.0;
    for (var index = 0; index < storedItems.length; index++) {
      final quantity = quantities[index];
      if (quantity == 0) continue;
      final item = {...storedItems[index], 'quantity': quantity};
      items.add(item);
      total += ((item['unitPrice'] as num?)?.toDouble() ?? 0) * quantity;
    }
    if (items.isEmpty) throw StateError('An order must contain an item.');

    await _orders.doc(id).update({
      'items': items,
      'total': total,
      'paymentMethod': paymentMethod,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteCustomerOrder(String id) async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('Sign in before deleting an order.');

    final document = await _orders.doc(id).get();
    final data = document.data();
    if (data == null || data['customerId'] != user.uid) {
      throw StateError('This order is not available to your account.');
    }
    if (data['status'] != 'Pending') {
      throw StateError('Only pending orders can be deleted.');
    }
    await _orders.doc(id).delete();
  }
}
