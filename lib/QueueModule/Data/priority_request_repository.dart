import 'package:cloud_firestore/cloud_firestore.dart';

/// `priority_requests/{bookingId}`: the patient's request for early medical attention
/// (Phase 3, Flow 5; FR-070, FR-083). The patient only sends it; the clinic records the outcome
/// and a receptionist alone moves the patient to the priority queue.
class PriorityRequest {
  const PriorityRequest({
    required this.bookingId,
    required this.condition,
    required this.description,
    required this.status,
    required this.createdAt,
  });

  final String bookingId;
  final String condition;
  final String description;

  /// received, doctorNotified, prioritized or declined.
  final String status;
  final DateTime createdAt;

  factory PriorityRequest.fromMap(String id, Map<String, dynamic> m) =>
      PriorityRequest(
        bookingId: id,
        condition: (m['condition'] as String?) ?? '',
        description: (m['description'] as String?) ?? '',
        status: (m['status'] as String?) ?? 'received',
        createdAt: (m['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      );
}

class PriorityRequestRepository {
  PriorityRequestRepository([FirebaseFirestore? db])
    : _items = (db ?? FirebaseFirestore.instance).collection(
        'priority_requests',
      );

  final CollectionReference<Map<String, dynamic>> _items;

  Stream<PriorityRequest?> watch(String bookingId) =>
      _items.doc(bookingId).snapshots().map((s) {
        final d = s.data();
        return d == null ? null : PriorityRequest.fromMap(s.id, d);
      });

  Future<void> send({
    required String bookingId,
    required String patientId,
    required String doctorId,
    required String branchId,
    required String condition,
    String description = '',
  }) => _items.doc(bookingId).set({
    'bookingId': bookingId,
    'patientId': patientId,
    'doctorId': doctorId,
    'branchId': branchId,
    'condition': condition,
    if (description.trim().isNotEmpty) 'description': description.trim(),
    'status': 'received',
    'createdAt': FieldValue.serverTimestamp(),
  });
}
