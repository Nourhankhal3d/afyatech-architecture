import 'package:cloud_firestore/cloud_firestore.dart';

/// Append-only: this class has no update or delete method, and the Security Rules deny both.
class AuditLogRepository {
  AuditLogRepository([FirebaseFirestore? db])
    : _logs = (db ?? FirebaseFirestore.instance).collection('audit_logs');

  final CollectionReference<Map<String, dynamic>> _logs;

  Future<void> append(Map<String, dynamic> entry) =>
      _logs.add({...entry, 'at': FieldValue.serverTimestamp()});

  /// FR-125.
  Stream<List<Map<String, dynamic>>> watchRecent({int limit = 50}) => _logs
      .orderBy('at', descending: true)
      .limit(limit)
      .snapshots()
      .map(
        (s) => [
          for (final d in s.docs) {'id': d.id, ...d.data()},
        ],
      );
}
