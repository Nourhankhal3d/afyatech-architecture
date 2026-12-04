import 'package:cloud_firestore/cloud_firestore.dart';

enum BookingStatus { paymentPending, confirmed, expired, cancelled }

enum BookingSource { app, reception }

/// The class diagram calls this class `Booking`; the code tree calls the file `BookingModel`.
typedef Booking = BookingModel;

class BookingModel {
  const BookingModel({
    required this.id,
    required this.patientId,
    required this.doctorId,
    required this.branchId,
    required this.slotId,
    required this.slotStart,
    required this.status,
    required this.source,
    this.holdExpiresAt,
    this.intake = const {},
  });

  final String id;
  final String patientId;
  final String doctorId;
  final String branchId;
  final String slotId;
  final DateTime slotStart;
  final BookingStatus status;
  final BookingSource source;
  final DateTime? holdExpiresAt;
  final Map<String, dynamic> intake;

  Map<String, dynamic> toMap() => {
        'patientId': patientId,
        'doctorId': doctorId,
        'branchId': branchId,
        'slotId': slotId,
        'slotStart': Timestamp.fromDate(slotStart),
        'status': status.name,
        'source': source.name,
        'holdExpiresAt': holdExpiresAt == null ? null : Timestamp.fromDate(holdExpiresAt!),
        'intake': intake,
      };

  factory BookingModel.fromMap(String id, Map<String, dynamic> m) => BookingModel(
        id: id,
        patientId: m['patientId'] as String,
        doctorId: m['doctorId'] as String,
        branchId: m['branchId'] as String,
        slotId: m['slotId'] as String,
        slotStart: (m['slotStart'] as Timestamp).toDate(),
        status: BookingStatus.values.byName(m['status'] as String),
        source: BookingSource.values.byName(m['source'] as String),
        holdExpiresAt: (m['holdExpiresAt'] as Timestamp?)?.toDate(),
        intake: Map<String, dynamic>.from(m['intake'] as Map? ?? const {}),
      );
}
