import 'package:flutter/foundation.dart';

import 'package:afyatech_architecture/PaymentModule/External/backend_failure.dart';
import 'package:afyatech_architecture/ReportingModule/Logic/report_service.dart';

/// FR-112 to FR-116: loads the server's scoped daily figures.
class ReportViewModel extends ChangeNotifier {
  ReportViewModel(this._service);

  final ReportService _service;

  DailyReport? report;
  String? error;
  bool busy = false;

  Future<void> load({
    required DateTime day,
    required List<String> branchIds,
  }) async {
    busy = true;
    error = null;
    report = null;
    notifyListeners();
    try {
      if (branchIds.isEmpty) {
        error = 'invalidArgument';
      } else {
        report = await _service.dailyReport(day: day, branchIds: branchIds);
      }
    } on BackendFailure catch (e) {
      error = e.errorKey;
    } catch (_) {
      error = 'unknown';
    } finally {
      busy = false;
      notifyListeners();
    }
  }
}
