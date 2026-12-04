import 'package:cloud_firestore/cloud_firestore.dart';

class ReportRepository {
  ReportRepository([FirebaseFirestore? db]) : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  /// Counts documents of one day for the given branches. [branchIds] holds 1 to 30 ids.
  Future<int> countForDay({
    required String collection,
    required String dateField,
    required List<String> branchIds,
    required DateTime day,
    String? status,
  }) async {
    final start = DateTime(day.year, day.month, day.day);
    var query = _db
        .collection(collection)
        .where('branchId', whereIn: branchIds)
        .where(dateField, isGreaterThanOrEqualTo: Timestamp.fromDate(start))
        .where(dateField, isLessThan: Timestamp.fromDate(start.add(const Duration(days: 1))));
    if (status != null) query = query.where('status', isEqualTo: status);
    return (await query.count().get()).count ?? 0;
  }
}
