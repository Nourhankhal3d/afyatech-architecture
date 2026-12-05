import 'package:afyatech_architecture/PaymentModule/Data/payment_repository.dart';
import 'package:afyatech_architecture/PaymentModule/External/backend_functions_client.dart';

enum PaymentStatus { pending, paid, failed, refunded }

/// The client starts a payment and reads its status. The amount, the payment record, the gateway
/// session and the paid/failed status are decided by Cloud Functions (`startPayment`, the signed
/// `paymentWebhook`, `recordClinicPaymentFn`); nothing here writes `payments`.
/// Payment never calls BookingModule: the booking is confirmed by the server when the webhook
/// arrives, and the UI refreshes from the booking and payment documents.
class PaymentService {
  PaymentService(this._backend, this._payments);

  final BackendFunctionsClient _backend;
  final PaymentRepository _payments;

  /// FR-038, FR-044. Only the booking id is sent; the fee comes from the doctor's record on the
  /// server. Fails with `failed-precondition` until a payment gateway is configured.
  Future<({String reference, Uri checkoutUrl})> startOnlinePayment(
    String bookingId,
  ) => _backend.startPayment(bookingId);

  /// FR-053: the server deducts the balance and confirms the booking; returns the new balance.
  Future<int> payWithBalance(String bookingId) async =>
      (await _backend.payWithBalance(bookingId)).balancePiasters;

  /// FR-040: a receptionist of the booking's branch records the payment taken at the clinic.
  Future<void> recordClinicPayment(String bookingId) =>
      _backend.recordClinicPayment(bookingId);

  /// Reads the server-written payment. Used by the UI to refresh after checkout, and for FR-042
  /// (check-in) and FR-043 (complete visit).
  Future<PaymentStatus?> statusOf(String bookingId) async {
    final raw = (await _payments.get(bookingId))?['status'];
    return PaymentStatus.values.where((s) => s.name == raw).firstOrNull;
  }

  Future<bool> isPaid(String bookingId) async =>
      await statusOf(bookingId) == PaymentStatus.paid;
}
