import 'package:flutter/foundation.dart';

import 'package:afyatech_architecture/MedicalFileModule/Logic/visit_service.dart';
import 'package:afyatech_architecture/PaymentModule/External/backend_failure.dart';

/// FR-100 to FR-107: the doctor's visit. The visit id is the booking id, so starting twice cannot
/// create two visits. Completing needs the payment to be recorded (checked here and by the rules).
class VisitViewModel extends ChangeNotifier {
  VisitViewModel(this._service);

  final VisitService _service;

  bool busy = false;
  bool started = false;
  bool completed = false;
  String? error;
  String? info;

  Future<void> start({
    required String bookingId,
    required String patientId,
    required String doctorId,
  }) => _run(() async {
    await _service.start(
      visitId: bookingId,
      bookingId: bookingId,
      patientId: patientId,
      doctorId: doctorId,
    );
    started = true;
  });

  Future<void> saveDiagnosis(String visitId, String diagnosis) =>
      _run(() async {
        await _service.recordDiagnosis(visitId, diagnosis);
        info = 'Diagnosis saved.';
      });

  Future<void> issuePrescription(
    String visitId,
    List<Map<String, dynamic>> medications,
  ) => _run(() async {
    await _service.issuePrescription(visitId, medications);
    info = 'Prescription saved.';
  });

  Future<void> complete(String visitId) => _run(() async {
    await _service.complete(visitId);
    completed = true;
  });

  Future<void> _run(Future<void> Function() action) async {
    busy = true;
    error = null;
    info = null;
    notifyListeners();
    try {
      await action();
    } on BackendFailure catch (e) {
      error = e.errorKey;
    } on StateError catch (e) {
      error = e.message.contains('payment')
          ? 'payment_required'
          : 'failedPrecondition';
    } catch (e) {
      error = e.toString().contains('permission-denied')
          ? 'permissionDenied'
          : 'unknown';
    } finally {
      busy = false;
      notifyListeners();
    }
  }
}
