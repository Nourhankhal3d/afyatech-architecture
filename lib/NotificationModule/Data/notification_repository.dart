import 'package:cloud_firestore/cloud_firestore.dart';

/// One item of the patient's inbox (`notifications/{id}`). Created by the backend only.
class PatientNotification {
  const PatientNotification({
    required this.id,
    required this.type,
    required this.read,
    required this.createdAt,
    this.bookingId,
    this.slotStart,
  });

  final String id;

  /// appointment_confirmed today. Other types (lab_result, turn_near, prescription, offer,
  /// reminder) render when a producer writes them; none exists yet.
  final String type;
  final bool read;
  final DateTime createdAt;
  final String? bookingId;
  final DateTime? slotStart;

  factory PatientNotification.fromMap(String id, Map<String, dynamic> m) =>
      PatientNotification(
        id: id,
        type: (m['type'] as String?) ?? 'unknown',
        read: m['read'] == true,
        createdAt: (m['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
        bookingId: m['bookingId'] as String?,
        slotStart: (m['slotStart'] as Timestamp?)?.toDate(),
      );
}

class NotificationRepository {
  NotificationRepository([FirebaseFirestore? db])
    : _items = (db ?? FirebaseFirestore.instance).collection('notifications');

  final CollectionReference<Map<String, dynamic>> _items;

  /// Newest first. Sorted here so no composite index is needed.
  Stream<List<PatientNotification>> watchFor(String userId) => _items
      .where('userId', isEqualTo: userId)
      .snapshots()
      .map(
        (s) =>
            [for (final d in s.docs) PatientNotification.fromMap(d.id, d.data())]
              ..sort((a, b) => b.createdAt.compareTo(a.createdAt)),
      );

  Future<void> markRead(String id) => _items.doc(id).update({'read': true});
}
