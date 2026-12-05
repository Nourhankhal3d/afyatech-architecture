import 'package:afyatech_architecture/BookingModule/Data/booking_model.dart';
import 'package:afyatech_architecture/BookingModule/Data/booking_repository.dart';
import 'package:afyatech_architecture/PaymentModule/External/backend_functions_client.dart';

/// What a client may do itself: hold a slot (the rules check the shape and the server time) and
/// cancel its own booking. Confirming a booking, expiring a hold and refunds are server-only:
/// they run in Cloud Functions (`choosePayAtClinic`, the payment webhook, `expireHolds`,
/// `onBookingCancelled`). There is no client fallback for them.
class BookingService {
  BookingService(this._repo, this._backend);

  final BookingRepository _repo;
  final BackendFunctionsClient _backend;

  /// FR-033 to FR-035: holds the slot as PaymentPending. The hold lasts 5 minutes from the
  /// server's `heldAt`; the server releases it, and confirms the booking after verified payment.
  Future<Booking> startOnlineBooking({
    required String patientId,
    required String doctorId,
    required String branchId,
    required String slotId,
    required DateTime slotStart,
    Map<String, dynamic> intake = const {},
  }) async {
    final booking = Booking(
      id: _repo.newId(),
      patientId: patientId,
      doctorId: doctorId,
      branchId: branchId,
      slotId: slotId,
      slotStart: slotStart,
      status: BookingStatus.paymentPending,
      source: BookingSource.app,
      intake: intake,
    );
    await _repo.holdSlot(booking);
    return booking;
  }

  /// FR-056: a receptionist books for a patient without the app. The booking is confirmed by the
  /// server (`choosePayAtClinic` accepts a receptionist of the booking's branch). If that call
  /// fails the slot stays held and the server's expiry job frees it.
  Future<Booking> createReceptionBooking({
    required String patientId,
    required String doctorId,
    required String branchId,
    required String slotId,
    required DateTime slotStart,
  }) async {
    final booking = Booking(
      id: _repo.newId(),
      patientId: patientId,
      doctorId: doctorId,
      branchId: branchId,
      slotId: slotId,
      slotStart: slotStart,
      status: BookingStatus.paymentPending,
      source: BookingSource.reception,
    );
    await _repo.holdSlot(booking);
    await _backend.choosePayAtClinic(booking.id);
    return booking;
  }

  /// FR-041 and FR-045: the server confirms the booking and creates the unpaid clinic payment.
  Future<void> confirmPayAtClinic(String bookingId) =>
      _backend.choosePayAtClinic(bookingId);

  /// FR-046, FR-048: the rules allow a patient to change only `status`. The server trigger
  /// `onBookingCancelled` decides on the refund or balance credit.
  Future<void> cancel(String bookingId) => _repo.cancel(bookingId);
}
