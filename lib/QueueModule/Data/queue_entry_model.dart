import 'package:cloud_firestore/cloud_firestore.dart';

enum QueueType { regular, priority }

enum QueueEntryStatus { waiting, called, late, noShow, removed, done }

class QueueEntryModel {
  const QueueEntryModel({
    required this.id,
    required this.queueId,
    required this.branchId,
    required this.patientId,
    required this.queueType,
    required this.status,
    required this.checkedInAt,
    this.calledAt,
  });

  /// Same as the booking id, so checking in twice cannot create two entries.
  final String id;

  /// One queue per doctor and branch (FR-065): `<doctorId>_<branchId>`.
  final String queueId;
  final String branchId;
  final String patientId;
  final QueueType queueType;
  final QueueEntryStatus status;
  final DateTime checkedInAt;
  final DateTime? calledAt;

  QueueEntryModel copyWith({
    QueueType? queueType,
    QueueEntryStatus? status,
    DateTime? checkedInAt,
    DateTime? calledAt,
  }) =>
      QueueEntryModel(
        id: id,
        queueId: queueId,
        branchId: branchId,
        patientId: patientId,
        queueType: queueType ?? this.queueType,
        status: status ?? this.status,
        checkedInAt: checkedInAt ?? this.checkedInAt,
        calledAt: calledAt ?? this.calledAt,
      );

  Map<String, dynamic> toMap() => {
        'queueId': queueId,
        'branchId': branchId,
        'patientId': patientId,
        'queueType': queueType.name,
        'status': status.name,
        'checkedInAt': Timestamp.fromDate(checkedInAt),
        'calledAt': calledAt == null ? null : Timestamp.fromDate(calledAt!),
      };

  factory QueueEntryModel.fromMap(String id, Map<String, dynamic> m) => QueueEntryModel(
        id: id,
        queueId: m['queueId'] as String,
        branchId: m['branchId'] as String,
        patientId: m['patientId'] as String,
        queueType: QueueType.values.byName(m['queueType'] as String),
        status: QueueEntryStatus.values.byName(m['status'] as String),
        checkedInAt: (m['checkedInAt'] as Timestamp).toDate(),
        calledAt: (m['calledAt'] as Timestamp?)?.toDate(),
      );
}
