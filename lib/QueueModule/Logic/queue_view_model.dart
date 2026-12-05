import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:afyatech_architecture/MedicalFileModule/Logic/medical_file_service.dart';
import 'package:afyatech_architecture/MedicalFileModule/Logic/visit_service.dart';
import 'package:afyatech_architecture/NotificationModule/Logic/notification_service.dart';
import 'package:afyatech_architecture/PaymentModule/External/backend_failure.dart';
import 'package:afyatech_architecture/PaymentModule/External/backend_functions_client.dart';
import 'package:afyatech_architecture/QueueModule/Data/queue_entry_model.dart';
import 'package:afyatech_architecture/QueueModule/Data/queue_repository.dart';
import 'package:afyatech_architecture/QueueModule/Logic/queue_service.dart';

class QueueViewModel extends ChangeNotifier {
  QueueViewModel(
    this._repo,
    this._service,
    this._notifications,
    this._files,
    this._backend,
  );

  final QueueRepository _repo;
  final QueueService _service;
  final NotificationService _notifications;
  final MedicalFileService _files;
  final BackendFunctionsClient _backend;

  String? error;
  bool busy = false;

  List<QueueEntryModel> entries = const [];
  StreamSubscription<List<QueueEntryModel>>? _sub;
  StreamSubscription<VisitCompleted>? _visitSub;

  QueueEntryModel? get next => _service.nextPatient(entries);

  void listen(String queueId) {
    _sub?.cancel();
    _sub = _repo.watchQueue(queueId).listen((e) {
      entries = e;
      notifyListeners();
    });
  }

  /// QueueModule consumes the visit-completed event published by MedicalFileModule.
  /// It is an event, not a dependency of MedicalFile on Queue, so the Uses graph has no cycle.
  void consume(Stream<VisitCompleted> events) {
    _visitSub?.cancel();
    _visitSub = events.listen(
      (v) => _repo.update(v.bookingId, {'status': QueueEntryStatus.done.name}),
    );
  }

  /// FR-081, FR-074, FR-098: call the next patient, send the 'your turn' alert
  /// (push, then SMS) and make the medical file available to the doctor.
  Future<void> callNext({required String doctorId}) async {
    final entry = next;
    if (entry == null) return;
    await _write(() async {
      await _repo.callEntry(entry.id);
      await _files.makeAvailableToDoctor(
        doctorId: doctorId,
        patientId: entry.patientId,
        bookingId: entry.id,
      );
      // No push/SMS provider is configured yet, so this delivers nothing and returns false.
      await _notifications.send(
        userId: entry.patientId,
        title: 'Your turn',
        body: 'The doctor is ready to see you.',
        critical: true,
      );
    });
  }

  /// FR-082: a receptionist marks a waiting patient late. The rules limit this to the branch.
  Future<void> markLate(QueueEntryModel e) => _write(
    () => _repo.update(e.id, {'status': _service.markLate(e).status.name}),
  );

  /// FR-083, FR-084: priority queue, receptionist only, with a reason. The reason is validated
  /// by QueueService; it is not stored (the data model has no field for it).
  Future<void> moveToPriority(
    QueueEntryModel e, {
    required String reason,
    required String actorRole,
  }) => _write(
    () => _repo.update(e.id, {
      'queueType': _service
          .moveToPriority(e, reason: reason, actorRole: actorRole)
          .queueType
          .name,
    }),
  );

  Future<void> _write(Future<void> Function() action) async {
    busy = true;
    error = null;
    notifyListeners();
    try {
      await action();
    } on BackendFailure catch (ex) {
      error = ex.errorKey;
    } on StateError {
      error = 'failedPrecondition';
    } on ArgumentError {
      error = 'invalidArgument';
    } catch (ex) {
      error = ex.toString().contains('permission-denied')
          ? 'permissionDenied'
          : 'unknown';
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  /// FR-086 to FR-088: a receptionist returns a late patient to the queue. The server checks the
  /// role and branch, and writes the new status and `checkedInAt`; the list refreshes from the
  /// queue stream. [presentAtClinic] is the receptionist's own check.
  Future<void> rejoinLate(
    String entryId, {
    required bool presentAtClinic,
  }) async {
    busy = true;
    error = null;
    notifyListeners();
    try {
      await _backend.rejoinLatePatient(
        entryId,
        presentAtClinic: presentAtClinic,
      );
    } on BackendFailure catch (e) {
      error = e.errorKey;
    } catch (_) {
      error = BackendFailureKind.unknown.name;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    _visitSub?.cancel();
    super.dispose();
  }
}
