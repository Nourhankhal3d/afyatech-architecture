import 'package:cloud_firestore/cloud_firestore.dart';

class NotificationLogRepository {
  NotificationLogRepository([FirebaseFirestore? db])
      : _logs = (db ?? FirebaseFirestore.instance).collection('notification_logs');

  final CollectionReference<Map<String, dynamic>> _logs;

  /// FR-127: every delivery attempt and its provider result is stored.
  Future<void> record({
    required String userId,
    required String channel,
    required bool delivered,
    required int attempt,
  }) =>
      _logs.add({
        'userId': userId,
        'channel': channel,
        'delivered': delivered,
        'attempt': attempt,
        'at': FieldValue.serverTimestamp(),
      });
}
