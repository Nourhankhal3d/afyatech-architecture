import 'package:flutter/foundation.dart';

import 'package:afyatech_architecture/PaymentModule/External/backend_failure.dart';
import 'package:afyatech_architecture/PaymentModule/Logic/payment_service.dart';

class PaymentViewModel extends ChangeNotifier {
  PaymentViewModel(this._service);

  final PaymentService _service;

  Uri? checkoutUrl;

  /// Stable error key (see [BackendFailure.errorKey]) or null.
  String? error;
  bool busy = false;
  bool recorded = false;
  PaymentStatus? status;

  /// Balance after a successful FR-053 payment, as returned by the server.
  int? balancePiasters;

  /// FR-038 / FR-044: asks the server for a checkout session. A repeat call after a failed
  /// payment starts a new attempt on the server.
  Future<void> pay(String bookingId) => _run(() async {
        checkoutUrl = (await _service.startOnlinePayment(bookingId)).checkoutUrl;
      });

  /// FR-053. The UI shows the server's result; nothing is deducted locally.
  Future<void> payWithBalance(String bookingId) => _run(() async {
        balancePiasters = await _service.payWithBalance(bookingId);
        status = await _service.statusOf(bookingId);
      });

  /// Re-reads the payment the server wrote (after the patient returns from checkout).
  Future<void> refresh(String bookingId) => _run(() async {
        status = await _service.statusOf(bookingId);
      });

  /// FR-040: receptionist records a clinic payment.
  Future<void> recordClinicPayment(String bookingId) => _run(() async {
        await _service.recordClinicPayment(bookingId);
        recorded = true;
        status = await _service.statusOf(bookingId);
      });

  Future<void> _run(Future<void> Function() action) async {
    busy = true;
    error = null;
    notifyListeners();
    try {
      await action();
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
