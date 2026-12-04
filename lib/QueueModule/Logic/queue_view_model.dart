import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:afyatech_architecture/MedicalFileModule/Logic/medical_file_service.dart';
import 'package:afyatech_architecture/MedicalFileModule/Logic/visit_service.dart';
import 'package:afyatech_architecture/NotificationModule/Logic/notification_service.dart';
import 'package:afyatech_architecture/QueueModule/Data/queue_entry_model.dart';
import 'package:afyatech_architecture/QueueModule/Data/queue_repository.dart';
import 'package:afyatech_architecture/QueueModule/Logic/queue_service.dart';

class QueueViewModel extends ChangeNotifier {
  QueueViewModel(this._repo, this._service, this._notifications, this._files);

  final QueueRepository _repo;
  final QueueService _service;
  final NotificationService _notifications;
  final MedicalFileService _files;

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
    _visitSub = events.listen((v) => _repo.update(v.bookingId, {'status': QueueEntryStatus.done.name}));
  }

  /// FR-081, FR-074, FR-098: call the next patient, send the 'your turn' alert
  /// (push, then SMS) and make the medical file available to the doctor.
  Future<void> callNext({required String doctorId}) async {
    final entry = next;
    if (entry == null) return;
    await _repo.callEntry(entry.id);
    await _files.makeAvailableToDoctor(
      doctorId: doctorId,
      patientId: entry.patientId,
      bookingId: entry.id,
    );
    await _notifications.send(
      userId: entry.patientId,
      title: 'Your turn',
      body: 'The doctor is ready to see you.',
      critical: true,
    );
  }

  @override
  void dispose() {
    _sub?.cancel();
    _visitSub?.cancel();
    super.dispose();
  }
}
