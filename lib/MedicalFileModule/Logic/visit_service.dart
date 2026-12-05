import 'dart:async';

import 'package:afyatech_architecture/MedicalFileModule/Data/visit_repository.dart';

class VisitCompleted {
  const VisitCompleted({
    required this.visitId,
    required this.bookingId,
    required this.patientId,
    required this.doctorId,
  });

  final String visitId;
  final String bookingId;
  final String patientId;
  final String doctorId;
}

class VisitService {
  /// [isPaymentRecorded] is injected (for example `PaymentService.isPaid`), so MedicalFileModule
  /// does not depend on PaymentModule.
  VisitService(this._visits, this._isPaymentRecorded);

  final VisitRepository _visits;
  final Future<bool> Function(String bookingId) _isPaymentRecorded;
  final _completed = StreamController<VisitCompleted>.broadcast();

  /// QueueModule listens to this stream.
  Stream<VisitCompleted> get visitCompleted => _completed.stream;

  Future<void> start({
    required String visitId,
    required String bookingId,
    required String patientId,
    required String doctorId,
  }) => _visits.save(visitId, {
    'bookingId': bookingId,
    'patientId': patientId,
    'doctorId': doctorId,
    'status': 'open',
  });

  /// FR-105 (optional).
  Future<void> recordDiagnosis(String visitId, String diagnosis) =>
      _visits.update(visitId, {'diagnosis': diagnosis});

  /// FR-106 (optional).
  Future<void> issuePrescription(
    String visitId,
    List<Map<String, dynamic>> medications,
  ) => _visits.update(visitId, {'prescription': medications});

  /// FR-107 and FR-043: a visit cannot be completed before the payment is recorded.
  Future<void> complete(String visitId) async {
    final visit = await _visits.get(visitId);
    if (visit == null) throw StateError('Visit $visitId not found');
    final bookingId = visit['bookingId'] as String;
    if (!await _isPaymentRecorded(bookingId)) {
      throw StateError(
        'The payment must be recorded before the visit is completed',
      );
    }
    await _visits.markCompleted(visitId);
    _completed.add(
      VisitCompleted(
        visitId: visitId,
        bookingId: bookingId,
        patientId: visit['patientId'] as String,
        doctorId: visit['doctorId'] as String,
      ),
    );
  }

  void dispose() => _completed.close();
}
