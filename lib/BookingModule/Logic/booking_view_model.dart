import 'package:flutter/foundation.dart';

import 'package:afyatech_architecture/BookingModule/Data/booking_model.dart';
import 'package:afyatech_architecture/BookingModule/Data/booking_repository.dart';
import 'package:afyatech_architecture/BookingModule/Logic/booking_service.dart';

class BookingViewModel extends ChangeNotifier {
  BookingViewModel(this._service);

  final BookingService _service;

  Booking? current;
  String? error;
  bool busy = false;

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
    } finally {
      busy = false;
      notifyListeners();
    }
  }
}
