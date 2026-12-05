import 'package:afyatech_architecture/PaymentModule/External/backend_functions_client.dart';

/// SEC-1: receptionist accounts are created by an administrator through `provisionReceptionistFn`.
/// A client cannot give itself a role or branches; the Security Rules refuse that and the server
/// checks that the caller is an administrator.
class StaffProvisioningService {
  StaffProvisioningService(this._backend);

  final BackendFunctionsClient _backend;

  Future<void> provisionReceptionist({
    required String email,
    required List<String> branchIds,
  }) => _backend.provisionReceptionist(email, branchIds);
}
