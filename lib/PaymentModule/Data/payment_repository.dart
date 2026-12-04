import 'package:cloud_firestore/cloud_firestore.dart';

class PaymentRepository {
  PaymentRepository([FirebaseFirestore? db]) : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _payments => _db.collection('payments');
  CollectionReference<Map<String, dynamic>> get _refunds => _db.collection('refund_requests');

  Future<void> save(String paymentId, Map<String, dynamic> data) =>
      _payments.doc(paymentId).set(data, SetOptions(merge: true));

  Future<Map<String, dynamic>?> get(String paymentId) async =>
      (await _payments.doc(paymentId).get()).data();

  Future<void> markStatus(String paymentId, String status) => _payments.doc(paymentId).update({
        'status': status,
        if (status == 'paid') 'paidAt': FieldValue.serverTimestamp(),
      });

  Future<void> saveRefundRequest(String refundId, Map<String, dynamic> data) =>
      _refunds.doc(refundId).set(data, SetOptions(merge: true));

  Future<Map<String, dynamic>?> getRefundRequest(String refundId) async =>
      (await _refunds.doc(refundId).get()).data();

  /// Administrator's list of refund requests (FR-055).
  Stream<List<Map<String, dynamic>>> watchPendingRefunds() => _refunds
      .where('status', isEqualTo: 'pending')
      .snapshots()
      .map((s) => [for (final d in s.docs) {'id': d.id, ...d.data()}]);
}
