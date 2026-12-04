import 'package:cloud_firestore/cloud_firestore.dart';

class ReportRepository {
  ReportRepository([FirebaseFirestore? db]) : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  /// Counts documents of one day for the given branches. [branchIds] holds 1 to 30 ids.
  ///
  /// A doctor passes [doctorId]: the query is then limited to that doctor's own documents, which
  /// is what the Security Rules require of a doctor (FR-115). Bookings and payments are filtered
  /// by `doctorId`; queue entries by `queueId` (`<doctorId>_<branchId>`). Without [doctorId] the
  /// query is branch-wide, for a receptionist or an administrator.
  Future<int> countForDay({
    required String collection,
    required String dateField,
    required List<String> branchIds,
    required DateTime day,
    String? status,
    String? doctorId,
  }) async {
    final start = DateTime(day.year, day.month, day.day);
    Query<Map<String, dynamic>> query = _db.collection(collection);
    if (doctorId != null && collection == 'queue_entries') {
      query = query.where('queueId', whereIn: [for (final b in branchIds) '${doctorId}_$b']);
    } else {
      query = query.where('branchId', whereIn: branchIds);
      if (doctorId != null) query = query.where('doctorId', isEqualTo: doctorId);
    }
    query = query
        .where(dateField, isGreaterThanOrEqualTo: Timestamp.fromDate(start))
        .where(dateField, isLessThan: Timestamp.fromDate(start.add(const Duration(days: 1))));
    if (status != null) query = query.where('status', isEqualTo: status);
    return (await query.count().get()).count ?? 0;
  }
}
