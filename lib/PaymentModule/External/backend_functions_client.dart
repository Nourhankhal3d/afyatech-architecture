import 'package:cloud_functions/cloud_functions.dart';

import 'package:afyatech_architecture/PaymentModule/External/backend_failure.dart';

/// Calls the trusted backend (functions/src/index.ts, Phase 2) for the operations the Security
/// Rules do not let a client do: confirming a booking, recording or starting a payment, refunds,
/// late-patient rejoin and the scoped daily report. No secret or privileged logic lives here; the
/// caller's identity and role are taken from Firebase Auth on the server.
///
/// Every failure is thrown as a [BackendFailure] (callable errors, including unauthenticated).
/// Not compiled: written without a Flutter SDK.
class BackendFunctionsClient {
  BackendFunctionsClient([FirebaseFunctions? functions])
    : _functions = functions ?? FirebaseFunctions.instanceFor(region: region);

  /// Must match `region` in functions/src/index.ts.
  static const region = 'europe-west1';

  final FirebaseFunctions _functions;

  Future<Map<String, dynamic>> _call(
    String name,
    Map<String, Object?> data,
  ) async {
    try {
      final result = await _functions
          .httpsCallable(name)
          .call<Map<Object?, Object?>>(data);
      return Map<String, dynamic>.from(result.data);
    } on FirebaseFunctionsException catch (e) {
      throw BackendFailure.fromCode(e.code, e.message);
    }
  }

  /// FR-038, FR-044. The amount is the doctor's fee, decided by the server.
  Future<({String reference, Uri checkoutUrl})> startPayment(
    String bookingId,
  ) async {
    final r = await _call('startPayment', {'bookingId': bookingId});
    return (
      reference: r['reference'] as String,
      checkoutUrl: Uri.parse(r['checkoutUrl'] as String),
    );
  }

  /// FR-053: pays the whole fee of the patient's own booking from the account balance. The server
  /// checks ownership, hold, fee and balance, deducts and confirms in one transaction. A repeat
  /// call returns `already_paid` and deducts nothing.
  Future<({String status, int balancePiasters})> payWithBalance(
    String bookingId,
  ) async {
    final r = await _call('payWithBalanceFn', {'bookingId': bookingId});
    return (
      status: r['status'] as String,
      balancePiasters: (r['balancePiasters'] as num).toInt(),
    );
  }

  /// FR-041, FR-045: the patient (or a receptionist of the branch) chooses payment at the clinic.
  Future<void> choosePayAtClinic(String bookingId) =>
      _call('choosePayAtClinic', {'bookingId': bookingId});

  /// FR-040: a receptionist of the booking's branch records the in-clinic payment.
  Future<void> recordClinicPayment(String bookingId) =>
      _call('recordClinicPaymentFn', {'bookingId': bookingId});

  /// FR-055: administrators only.
  Future<void> processRefund(String refundId) =>
      _call('processRefundFn', {'refundId': refundId});

  /// FR-086 to FR-088: [presentAtClinic] is the receptionist's check that the patient is there.
  Future<void> rejoinLatePatient(
    String entryId, {
    required bool presentAtClinic,
  }) => _call('rejoinLate', {
    'entryId': entryId,
    'presentAtClinic': presentAtClinic,
  });

  /// SEC-1: administrators only.
  Future<void> provisionReceptionist(String email, List<String> branchIds) =>
      _call('provisionReceptionistFn', {
        'email': email,
        'branchIds': branchIds,
      });

  /// FR-112 to FR-116. [day] is `YYYY-MM-DD`; the server scopes the figures to the caller.
  Future<({int bookings, int attendance, int payments})> dailyReport(
    String day,
    List<String> branchIds, {
    int? utcOffsetMinutes,
  }) async {
    final r = await _call('getDailyReport', {
      'day': day,
      'branchIds': branchIds,
      if (utcOffsetMinutes != null) 'utcOffsetMinutes': utcOffsetMinutes,
    });
    return (
      bookings: (r['bookings'] as num).toInt(),
      attendance: (r['attendance'] as num).toInt(),
      payments: (r['payments'] as num).toInt(),
    );
  }
}
