import 'package:cloud_firestore/cloud_firestore.dart' show FirebaseException;
import 'package:flutter/foundation.dart';

import 'package:afyatech_architecture/BookingModule/Data/booking_model.dart';
import 'package:afyatech_architecture/BookingModule/Data/booking_repository.dart';
import 'package:afyatech_architecture/BookingModule/Logic/booking_service.dart';
import 'package:afyatech_architecture/PaymentModule/External/backend_failure.dart';

class BookingViewModel extends ChangeNotifier {
  BookingViewModel(this._service);

  final BookingService _service;

  Booking? current;
  String? error;
  bool busy = false;
  bool confirmedAtClinic = false;
  bool cancelled = false;

  Future<void> book({
    required String patientId,
    required String doctorId,
    required String branchId,
    required String slotId,
    required DateTime slotStart,
    Map<String, dynamic> intake = const {},
  }) async {
    busy = true;
    error = null;
    notifyListeners();
    try {
      current = await _service.startOnlineBooking(
        patientId: patientId,
        doctorId: doctorId,
        branchId: branchId,
        slotId: slotId,
        slotStart: slotStart,
        intake: intake,
      );
    } on SlotTakenException {
      error = 'slot_taken';
    } catch (e) {
      error = _key(e);
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  /// FR-041: the patient chooses to pay at the clinic. The server confirms the booking.
  Future<void> payAtClinic(String bookingId) async {
    busy = true;
    error = null;
    notifyListeners();
    try {
      await _service.confirmPayAtClinic(bookingId);
      confirmedAtClinic = true;
    } catch (e) {
      error = _key(e);
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<void> cancel(String bookingId) async {
    busy = true;
    error = null;
    notifyListeners();
    try {
      await _service.cancel(bookingId);
      cancelled = true;
    } catch (e) {
      error = _key(e);
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  static String _key(Object e) => e is BackendFailure
      ? e.errorKey
      : e is FirebaseException
      ? e
            .code // for example permission-denied or unauthenticated from Firestore
      : BackendFailureKind.unknown.name;
}
