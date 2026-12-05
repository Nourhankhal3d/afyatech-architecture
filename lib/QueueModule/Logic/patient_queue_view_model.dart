import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:afyatech_architecture/PaymentModule/External/backend_failure.dart';
import 'package:afyatech_architecture/QueueModule/Data/queue_entry_model.dart';
import 'package:afyatech_architecture/QueueModule/Data/queue_repository.dart';
import 'package:afyatech_architecture/QueueModule/Logic/check_in_service.dart';
import 'package:afyatech_architecture/QueueModule/Logic/queue_service.dart';

/// The patient's view of one queue (FR-066 to FR-069, FR-078, FR-092): position and wait come
/// from the live queue; check-in and declining are rule-checked writes.
class PatientQueueViewModel extends ChangeNotifier {
  PatientQueueViewModel(
    this._repo,
    this._service,
    this._checkIn,
    this._isPaid, {
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final QueueRepository _repo;
  final QueueService _service;
  final CheckInService _checkIn;
  final Future<bool> Function(String bookingId) _isPaid;
  final DateTime Function() _now;

  List<QueueEntryModel> entries = const [];
  String? error;
  bool busy = false;
  StreamSubscription<List<QueueEntryModel>>? _sub;

  void listen(String queueId) {
    _sub?.cancel();
    _sub = _repo
        .watchQueue(queueId)
        .listen(
          (e) {
            entries = e;
            notifyListeners();
          },
          onError: (Object _) {
            error = 'unavailable';
            notifyListeners();
          },
        );
  }

  QueueEntryModel? mine(String bookingId) {
    for (final e in entries) {
      if (e.id == bookingId) return e;
    }
    return null;
  }

  int? positionOf(String bookingId) => _service.positionOf(bookingId, entries);
  int? patientsAhead(String bookingId) =>
      _service.patientsAhead(bookingId, entries);
  DateTime? estimatedEntry(String bookingId) =>
      _service.estimatedEntry(bookingId, entries, _now());

  /// FR-078 and FR-042: the fee must be recorded first; the server-written payment is read here
  /// and the rules check it again.
  Future<void> checkIn({
    required String queueId,
    required String branchId,
    required String bookingId,
    required String patientId,
  }) => _run(() async {
    final paid = await _isPaid(bookingId);
    if (!paid) {
      error = 'payment_required';
      return;
    }
    await _checkIn.checkIn(
      queueId: queueId,
      branchId: branchId,
      bookingId: bookingId,
      patientId: patientId,
      feePaid: true,
    );
  });

  /// FR-092: a late patient may decline; the rules allow only late -> removed for the owner.
  Future<void> decline(String bookingId) => _run(
    () => _repo.update(bookingId, {'status': QueueEntryStatus.removed.name}),
  );

  Future<void> _run(Future<void> Function() action) async {
    busy = true;
    error = null;
    notifyListeners();
    try {
      await action();
    } on BackendFailure catch (e) {
      error = e.errorKey;
    } catch (e) {
      error = e.toString().contains('permission-denied')
          ? 'permissionDenied'
          : 'unknown';
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
