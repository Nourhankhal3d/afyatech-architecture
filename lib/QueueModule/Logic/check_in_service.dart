import 'package:afyatech_architecture/QueueModule/Data/queue_entry_model.dart';
import 'package:afyatech_architecture/QueueModule/Data/queue_repository.dart';

class CheckInService {
  CheckInService(this._repo, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final QueueRepository _repo;
  final DateTime Function() _now;

  /// FR-078 and FR-079. The patient enters the queue as Waiting, and only after the
  /// consultation fee is recorded (FR-042); otherwise the receptionist records payment first.
  /// Calling it again for the same booking returns the existing entry (it is never duplicated
  /// or reset). The returned entry carries the server's check-in time.
  Future<QueueEntryModel> checkIn({
    required String queueId,
    required String branchId,
    required String bookingId,
    required String patientId,
    required bool feePaid,
    bool priority = false,
  }) async {
    if (!feePaid)
      throw StateError('The consultation fee must be recorded before check-in');
    final entry = QueueEntryModel(
      id: bookingId,
      queueId: queueId,
      branchId: branchId,
      patientId: patientId,
      queueType: priority ? QueueType.priority : QueueType.regular,
      status: QueueEntryStatus.waiting,
      checkedInAt: _now(),
    );
    final stored = await _repo.checkIn(entry);
    if (stored.patientId != patientId) {
      throw StateError(
        'Booking $bookingId is already checked in by another patient',
      );
    }
    return stored;
  }
}
