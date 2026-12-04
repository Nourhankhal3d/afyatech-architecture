import 'package:afyatech_architecture/PaymentModule/Data/balance_repository.dart';
import 'package:afyatech_architecture/PaymentModule/Data/payment_repository.dart';
import 'package:afyatech_architecture/PaymentModule/External/payment_adapter.dart';

/// Whether a cancellation is eligible is decided by the caller with CancellationPolicy
/// (BookingModule), so PaymentModule has no dependency on BookingModule.
class RefundService {
  RefundService(this._balances, this._payments, this._adapter);

  final BalanceRepository _balances;
  final PaymentRepository _payments;
  final PaymentAdapter _adapter;

  /// FR-050 and FR-051: credit an eligible online fee to the patient's balance.
  Future<void> creditToBalance(String patientId, int amountPiasters) =>
      _balances.credit(patientId, amountPiasters);

  /// FR-054: the patient asks for a refund to the original payment method. The Security Rules
  /// require [refundId] to equal [paymentId] (one request per payment) and the payment to belong
  /// to the patient's own booking and be paid.
  Future<void> requestRefund({
    required String refundId,
    required String paymentId,
    required String patientId,
    required int amountPiasters,
  }) =>
      _payments.saveRefundRequest(refundId, {
        'paymentId': paymentId,
        'patientId': patientId,
        'amountPiasters': amountPiasters,
        'status': 'pending',
      });

  /// FR-055: an administrator processes the request through the gateway adapter.
  Future<void> processRefund(String refundId) async {
    final request = await _payments.getRefundRequest(refundId);
    if (request == null) throw StateError('Refund request $refundId not found');
    if (request['status'] != 'pending') return;
    final payment = await _payments.get(request['paymentId'] as String);
    final reference = payment?['reference'] as String?;
    if (reference == null) throw StateError('Payment has no gateway reference');
    await _adapter.refund(
      paymentReference: reference,
      amountPiasters: (request['amountPiasters'] as num).toInt(),
      idempotencyKey: 'refund-$refundId',
    );
    await _payments.saveRefundRequest(refundId, {'status': 'processed'});
  }
}
