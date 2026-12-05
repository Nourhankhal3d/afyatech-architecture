import 'package:cloud_firestore/cloud_firestore.dart';

/// Read-only: the balance is credited by `onBookingCancelled` on the server. Amounts are integer
/// piasters. Paying with the balance (FR-053) has no backend function yet, so it is not offered.
class BalanceRepository {
  BalanceRepository([FirebaseFirestore? db]) : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _balances => _db.collection('account_balances');

  Future<int> get(String patientId) async =>
      ((await _balances.doc(patientId).get()).data()?['amountPiasters'] as num?)?.toInt() ?? 0;
}
