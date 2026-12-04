import 'package:flutter/foundation.dart';

import 'package:afyatech_architecture/PaymentModule/Logic/payment_service.dart';

class PaymentViewModel extends ChangeNotifier {
  PaymentViewModel(this._service);

  final PaymentService _service;

  Uri? checkoutUrl;
  String? error;
  bool busy = false;
  int _attempt = 0;

  Future<void> pay({
    required String bookingId,
    required String doctorId,
    required String branchId,
    required int amountPiasters,
  }) async {
    busy = true;
    error = null;
    notifyListeners();
    try {
      final session = await _service.startOnlinePayment(
        bookingId: bookingId,
        doctorId: doctorId,
        branchId: branchId,
        amountPiasters: amountPiasters,
        attempt: ++_attempt,
      );
      checkoutUrl = session.checkoutUrl;
    } catch (e) {
      error = e.toString();
    } finally {
      busy = false;
      notifyListeners();
    }
  }
}
