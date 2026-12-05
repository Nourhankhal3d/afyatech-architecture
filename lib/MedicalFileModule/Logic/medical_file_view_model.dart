import 'package:flutter/foundation.dart';

import 'package:afyatech_architecture/MedicalFileModule/Logic/medical_file_service.dart';

class MedicalFileViewModel extends ChangeNotifier {
  MedicalFileViewModel(this._service);

  final MedicalFileService _service;

  Map<String, dynamic>? file;
  String? error;
  bool busy = false;

  Future<void> load({
    required String actorId,
    required String actorRole,
    required String patientId,
  }) async {
    busy = true;
    error = null;
    notifyListeners();
    try {
      file = await _service.open(
        actorId: actorId,
        actorRole: actorRole,
        patientId: patientId,
      );
    } on AccessDeniedException catch (e) {
      file = null;
      error = e.message;
    } catch (_) {
      file = null;
      error = 'unavailable';
    } finally {
      busy = false;
      notifyListeners();
    }
  }
}
