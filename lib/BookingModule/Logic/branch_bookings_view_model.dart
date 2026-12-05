import 'package:flutter/foundation.dart';

import 'package:afyatech_architecture/BookingModule/Data/booking_model.dart';
import 'package:afyatech_architecture/PaymentModule/External/backend_failure.dart';
import 'package:afyatech_architecture/PaymentModule/Logic/payment_service.dart';
import 'package:afyatech_architecture/QueueModule/Logic/check_in_service.dart';

/// FR-040, FR-042, FR-078: at the desk a receptionist records the clinic payment of a confirmed
/// booking, then checks the patient in. The payment is recorded by the server (`recordClinicPaymentFn`);
/// the check-in is a rule-checked write that needs the payment to be paid.
class BranchBookingsViewModel extends ChangeNotifier {
  BranchBookingsViewModel(this._payments, this._checkIn);

  final PaymentService _payments;
  final CheckInService _checkIn;

  bool busy = false;
  String? error;
  String? info;

  Future<void> recordPayment(Booking b) => _run(() async {
        await _payments.recordClinicPayment(b.id);
        info = 'Payment recorded.';
      });

  Future<void> checkIn(Booking b) => _run(() async {
        if (!await _payments.isPaid(b.id)) {
          error = 'payment_required';
          return;
        }
        await _checkIn.checkIn(
          queueId: '${b.doctorId}_${b.branchId}',
          branchId: b.branchId,
          bookingId: b.id,
          patientId: b.patientId,
          feePaid: true,
        );
        info = 'Patient checked in.';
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
    } on StateError {
      error = 'failedPrecondition';
    } catch (e) {
      error = e.toString().contains('permission-denied') ? 'permissionDenied' : 'unknown';
    } finally {
      busy = false;
      notifyListeners();
    }
  }
}
