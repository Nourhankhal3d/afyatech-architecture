import 'package:flutter/foundation.dart';

import 'package:afyatech_architecture/IdentityModule/Logic/staff_provisioning_service.dart';
import 'package:afyatech_architecture/IdentityModule/Logic/verification_service.dart';
import 'package:afyatech_architecture/PaymentModule/External/backend_failure.dart';

/// Administrator actions that change accounts: doctor approval and rejection (FR-009, FR-010) and
/// receptionist provisioning (SEC-1). The server and the Security Rules decide who may do them.
class AdminViewModel extends ChangeNotifier {
  AdminViewModel(this._verification, this._staff);

  final VerificationService _verification;
  final StaffProvisioningService _staff;

  bool busy = false;
  String? error;
  String? info;

  Future<void> approve(String doctorId) =>
      _run(() => _verification.approve(doctorId), 'Doctor approved.');
  Future<void> reject(String doctorId) =>
      _run(() => _verification.reject(doctorId), 'Doctor rejected.');

  Future<void> provisionReceptionist(String email, List<String> branchIds) =>
      _run(
        () => _staff.provisionReceptionist(email: email, branchIds: branchIds),
        'Receptionist provisioned.',
      );

  Future<void> _run(Future<void> Function() action, String ok) async {
    busy = true;
    error = null;
    info = null;
    notifyListeners();
    try {
      await action();
      info = ok;
    } on BackendFailure catch (e) {
      error = e.errorKey;
    } on StateError {
      error = 'failedPrecondition';
    } catch (e) {
      error = e.toString().contains('permission-denied')
          ? 'permissionDenied'
          : 'unknown';
    } finally {
      busy = false;
      notifyListeners();
    }
  }
}
