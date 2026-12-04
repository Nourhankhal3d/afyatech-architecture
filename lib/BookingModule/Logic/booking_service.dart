import 'package:afyatech_architecture/BookingModule/Data/booking_model.dart';
import 'package:afyatech_architecture/BookingModule/Data/booking_repository.dart';

class BookingService {
  BookingService(
    this._repo, {
    this.holdDuration = const Duration(minutes: 5),
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final BookingRepository _repo;

  /// A held slot is released this long after the server stamped the hold (`heldAt`), so a failed
  /// payment frees it within 5 minutes (REL-2). The client does not choose the expiry time.
  final Duration holdDuration;
  final DateTime Function() _now;

  /// FR-033 to FR-035: holds the slot as PaymentPending until payment is verified.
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

  /// FR-056: a receptionist books for a patient without the app.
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
    await _repo.confirm(booking.id);
    return booking;
  }

  /// Called only after the payment callback signature is verified (SEC-4, REL-2).
  Future<void> confirmAfterVerifiedPayment(String bookingId) => _repo.confirm(bookingId);

  /// FR-041 and FR-045: pay-at-clinic bookings are confirmed without online payment.
  Future<void> confirmPayAtClinic(String bookingId) => _repo.confirm(bookingId);

  Future<void> releaseHold(String bookingId) => _repo.release(bookingId);

  Future<void> cancel(String bookingId) => _repo.cancel(bookingId);

  /// Run on a schedule (Cloud Tasks / Cloud Scheduler). Returns how many holds were released.
  Future<int> releaseExpiredHolds() async {
    final expired = await _repo.findExpiredHolds(_now().subtract(holdDuration));
    for (final b in expired) {
      await _repo.release(b.id);
    }
    return expired.length;
  }
}
