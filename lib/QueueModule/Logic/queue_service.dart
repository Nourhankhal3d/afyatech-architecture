import 'package:afyatech_architecture/QueueModule/Data/queue_entry_model.dart';

/// Pure queue rules with no Firebase dependency, so they run as unit tests without a device
/// (TEST-1).
class QueueService {
  const QueueService({
    this.consultationDuration = const Duration(minutes: 15),
    this.noShowAfter = const Duration(minutes: 15),
  });

  final Duration consultationDuration;

  /// FR-091: default 15 minutes, to be confirmed by the team and set by the clinic.
  final Duration noShowAfter;

  /// Waiting patients in call order: priority first (FR-070), then by check-in time.
  List<QueueEntryModel> waiting(Iterable<QueueEntryModel> all) {
    final list = all
        .where((e) => e.status == QueueEntryStatus.waiting)
        .toList();
    list.sort((a, b) {
      if (a.queueType != b.queueType)
        return a.queueType == QueueType.priority ? -1 : 1;
      return a.checkedInAt.compareTo(b.checkedInAt);
    });
    return list;
  }

  QueueEntryModel? nextPatient(Iterable<QueueEntryModel> all) {
    final w = waiting(all);
    return w.isEmpty ? null : w.first;
  }

  /// FR-066: 1-based queue number, or null when the patient is not waiting.
  int? positionOf(String entryId, Iterable<QueueEntryModel> all) {
    final i = waiting(all).indexWhere((e) => e.id == entryId);
    return i < 0 ? null : i + 1;
  }

  /// FR-067.
  int? patientsAhead(String entryId, Iterable<QueueEntryModel> all) {
    final position = positionOf(entryId, all);
    return position == null ? null : position - 1;
  }

  /// FR-068.
  DateTime? estimatedEntry(
    String entryId,
    Iterable<QueueEntryModel> all,
    DateTime now,
  ) {
    final ahead = patientsAhead(entryId, all);
    return ahead == null ? null : now.add(consultationDuration * ahead);
  }

  /// FR-082.
  QueueEntryModel markLate(QueueEntryModel e) =>
      e.copyWith(status: QueueEntryStatus.late);

  /// FR-086 and FR-088: a late patient who confirms gets a new turn at the end of the
  /// regular queue. The caller checks presence at the clinic first (FR-087).
  QueueEntryModel rejoin(QueueEntryModel e, DateTime now) {
    if (e.status != QueueEntryStatus.late)
      throw StateError('Only a late patient can rejoin');
    return e.copyWith(
      status: QueueEntryStatus.waiting,
      queueType: QueueType.regular,
      checkedInAt: now,
    );
  }

  /// FR-092.
  QueueEntryModel decline(QueueEntryModel e) =>
      e.copyWith(status: QueueEntryStatus.removed);

  /// FR-083 and FR-084: only a receptionist may do this, and a reason is required.
  QueueEntryModel moveToPriority(
    QueueEntryModel e, {
    required String reason,
    required String actorRole,
  }) {
    if (actorRole != 'receptionist')
      throw StateError(
        'Only a receptionist can move a patient to the priority queue',
      );
    if (reason.trim().isEmpty)
      throw ArgumentError.value(reason, 'reason', 'a reason is required');
    return e.copyWith(queueType: QueueType.priority);
  }

  /// FR-091.
  bool shouldMarkNoShow(QueueEntryModel e, DateTime now) =>
      e.status == QueueEntryStatus.called &&
      e.calledAt != null &&
      now.difference(e.calledAt!) >= noShowAfter;
}
