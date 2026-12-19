import 'package:cloud_firestore/cloud_firestore.dart';

class AdminRepo {
  final FirebaseFirestore _db;
  AdminRepo({FirebaseFirestore? db}) : _db = db ?? FirebaseFirestore.instance;

  Stream<QuerySnapshot<Map<String, dynamic>>> watchProducts() {
    return _db.collection('products').orderBy('updatedAt', descending: true).snapshots();
  }

  Future<void> upsertProduct({
    String? id,
    required String name,
    required String description,
    required String category,
    required double price,
    required String sellerPhone,
    required bool isActive,
  }) async {
    final now = FieldValue.serverTimestamp();

    final data = {
      'name': name,
      'description': description,
      'category': category,
      'price': price,
      'sellerPhone': sellerPhone,
      'isActive': isActive,
      'updatedAt': now,
      if (id == null) 'createdAt': now,
    };

    if (id == null) {
      await _db.collection('products').add(data);
    } else {
      await _db.collection('products').doc(id).set(data, SetOptions(merge: true));
    }
  }

  Future<void> toggleProductActive(String id, bool active) async {
    await _db.collection('products').doc(id).update({
      'isActive': active,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> watchOrders() {
    return _db.collection('orders').orderBy('createdAt', descending: true).snapshots();
  }

  Future<void> updateOrderStatus(String orderId, String status) async {
    await _db.collection('orders').doc(orderId).update({'status': status});
  }
}
