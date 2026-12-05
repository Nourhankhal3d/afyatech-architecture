import 'package:flutter/foundation.dart';

import 'package:afyatech_architecture/PaymentModule/External/backend_failure.dart';
import 'package:afyatech_architecture/PaymentModule/Logic/refund_service.dart';

class RefundViewModel extends ChangeNotifier {
  RefundViewModel(this._service);

  final RefundService _service;

  String? error;
  bool busy = false;
  bool done = false;

  Future<void> request({
    required String paymentId,
    required String patientId,
    required int amountPiasters,
  }) =>
      _run(() => _service.requestRefund(
            refundId: paymentId, // the rules require refundId == paymentId
            paymentId: paymentId,
            patientId: patientId,
            amountPiasters: amountPiasters,
          ));

  /// Administrators only (checked by the server).
  Future<void> process(String refundId) => _run(() => _service.processRefund(refundId));

  Future<void> _run(Future<void> Function() action) async {
    busy = true;
    error = null;
    done = false;
    notifyListeners();
    try {
      await action();
      done = true;
    } on BackendFailure catch (e) {
      error = e.errorKey;
    } catch (_) {
      error = BackendFailureKind.unknown.name;
    } finally {
      busy = false;
      notifyListeners();
    }
  }
}
