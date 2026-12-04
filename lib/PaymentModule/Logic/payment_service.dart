import 'dart:convert';

import 'package:afyatech_architecture/PaymentModule/Data/payment_repository.dart';
import 'package:afyatech_architecture/PaymentModule/External/payment_adapter.dart';
import 'package:afyatech_architecture/PaymentModule/External/webhook_receiver.dart';

enum PaymentStatus { pending, paid, failed, refunded }

class PaymentOutcome {
  const PaymentOutcome(this.bookingId, this.status);

  final String bookingId;
  final PaymentStatus status;
}

/// Payment never calls BookingModule (Booking uses Payment, not the reverse).
/// The caller reads the [PaymentOutcome] and confirms or releases the booking.
class PaymentService {
  PaymentService(this._adapter, this._receiver, this._payments);

  final PaymentAdapter _adapter;
  final WebhookReceiver _receiver;
  final PaymentRepository _payments;

  /// FR-038. Each attempt has its own idempotency key, so a retry after a failure
  /// (FR-044) creates a new charge, while a repeated request for the same attempt does not.
  Future<PaymentSession> startOnlinePayment({
    required String bookingId,
    required String doctorId,
    required String branchId,
    required int amountPiasters,
    int attempt = 1,
  }) async {
    final session = await _adapter.createPayment(
      idempotencyKey: 'booking-$bookingId-attempt-$attempt',
      amountPiasters: amountPiasters,
      bookingId: bookingId,
    );
    await _payments.save(bookingId, {
      'bookingId': bookingId,
      'doctorId': doctorId,
      'branchId': branchId,
      'amountPiasters': amountPiasters,
      'method': 'online',
      'status': PaymentStatus.pending.name,
      'reference': session.reference,
    });
    return session;
  }

  /// SEC-4: returns null (reject with 401) unless the callback signature is valid.
  Future<PaymentOutcome?> handleCallback({required String rawBody, required String signature}) async {
    if (!_receiver.isSignatureValid(rawBody, signature)) return null;
    final json = jsonDecode(rawBody) as Map<String, dynamic>;
    final bookingId = json['bookingId'] as String;
    final existing = await _payments.get(bookingId);
    if (existing?['status'] == PaymentStatus.paid.name) {
      return PaymentOutcome(bookingId, PaymentStatus.paid); // duplicate or late callback
    }
    final status = json['status'] == 'paid' ? PaymentStatus.paid : PaymentStatus.failed;
    await _payments.markStatus(bookingId, status.name);
    return PaymentOutcome(bookingId, status);
  }

  /// FR-040: the receptionist records a consultation payment taken at the clinic.
  Future<void> recordClinicPayment({
    required String bookingId,
    required String doctorId,
    required String branchId,
    required int amountPiasters,
  }) async {
    await _payments.save(bookingId, {
      'bookingId': bookingId,
      'doctorId': doctorId,
      'branchId': branchId,
      'amountPiasters': amountPiasters,
      'method': 'clinic',
      'status': PaymentStatus.pending.name,
    });
    await _payments.markStatus(bookingId, PaymentStatus.paid.name);
  }

  /// Used for FR-042 (check-in) and FR-043 (complete visit).
  Future<bool> isPaid(String bookingId) async =>
      (await _payments.get(bookingId))?['status'] == PaymentStatus.paid.name;
}
