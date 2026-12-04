import 'package:cloud_firestore/cloud_firestore.dart';

/// Amounts are integer piasters to avoid floating point errors.
class BalanceRepository {
  BalanceRepository([FirebaseFirestore? db]) : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _balances => _db.collection('account_balances');

  Future<int> get(String patientId) async =>
      ((await _balances.doc(patientId).get()).data()?['amountPiasters'] as num?)?.toInt() ?? 0;

  Future<void> credit(String patientId, int amountPiasters) => _balances.doc(patientId).set({
        'amountPiasters': FieldValue.increment(amountPiasters),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

  /// FR-053: pay with the balance. Fails when the balance is too low.
  Future<void> debit(String patientId, int amountPiasters) => _db.runTransaction((tx) async {
        final ref = _balances.doc(patientId);
        final current = ((await tx.get(ref)).data()?['amountPiasters'] as num?)?.toInt() ?? 0;
        if (current < amountPiasters) throw StateError('Insufficient balance');
        tx.set(ref, {
          'amountPiasters': current - amountPiasters,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      });
}
