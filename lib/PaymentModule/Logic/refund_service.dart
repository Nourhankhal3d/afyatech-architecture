import 'package:afyatech_architecture/PaymentModule/Data/payment_repository.dart';
import 'package:afyatech_architecture/PaymentModule/External/backend_functions_client.dart';

/// Whether a cancellation is eligible, the balance credit and the gateway refund are decided on
/// the server (`onBookingCancelled`, `processRefundFn`). The client only files a request and, for
/// an administrator, asks the server to process it.
class RefundService {
  RefundService(this._payments, this._backend);

  final PaymentRepository _payments;
  final BackendFunctionsClient _backend;

  /// FR-054: the patient asks for a refund to the original payment method. The Security Rules
  /// require [refundId] to equal [paymentId] (one request per payment) and the payment to belong
  /// to the patient's own booking and be paid.
  Future<void> requestRefund({
    required String refundId,
    required String paymentId,
    required String patientId,
    required int amountPiasters,
  }) =>
      _payments.createRefundRequest(refundId, {
        'paymentId': paymentId,
        'patientId': patientId,
        'amountPiasters': amountPiasters,
        'status': 'pending',
      });

  /// FR-055: administrators only; the server checks the role, calls the gateway and marks the
  /// request processed. Fails with `failed-precondition` until a payment gateway is configured.
  Future<void> processRefund(String refundId) => _backend.processRefund(refundId);
}
