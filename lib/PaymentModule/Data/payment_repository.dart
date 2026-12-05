import 'package:cloud_firestore/cloud_firestore.dart';

/// Read access to payments (written by the server only) and creation of refund requests.
class PaymentRepository {
  PaymentRepository([FirebaseFirestore? db])
    : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _payments =>
      _db.collection('payments');
  CollectionReference<Map<String, dynamic>> get _refunds =>
      _db.collection('refund_requests');

  Future<Map<String, dynamic>?> get(String paymentId) async =>
      (await _payments.doc(paymentId).get()).data();

  /// Create only. Status changes are made by the server (`processRefundFn`).
  Future<void> createRefundRequest(
    String refundId,
    Map<String, dynamic> data,
  ) => _refunds.doc(refundId).set(data);

  Future<Map<String, dynamic>?> getRefundRequest(String refundId) async =>
      (await _refunds.doc(refundId).get()).data();

  /// Administrator's list of refund requests (FR-055).
  Stream<List<Map<String, dynamic>>> watchPendingRefunds() => _refunds
      .where('status', isEqualTo: 'pending')
      .snapshots()
      .map(
        (s) => [
          for (final d in s.docs) {'id': d.id, ...d.data()},
        ],
      );
}
