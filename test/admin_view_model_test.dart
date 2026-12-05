import 'package:flutter_test/flutter_test.dart';

import 'package:afyatech_architecture/IdentityModule/Data/doctor_repository.dart';
import 'package:afyatech_architecture/IdentityModule/Logic/admin_view_model.dart';
import 'package:afyatech_architecture/IdentityModule/Logic/staff_provisioning_service.dart';
import 'package:afyatech_architecture/IdentityModule/Logic/verification_service.dart';
import 'package:afyatech_architecture/PaymentModule/External/backend_failure.dart';
import 'package:afyatech_architecture/PaymentModule/External/backend_functions_client.dart';

class FakeDoctors implements DoctorRepository {
  final status = <String, String>{'d1': 'pending', 'd2': 'approved'};
  @override
  Future<String?> getStatus(String doctorId) async => status[doctorId];
  @override
  Future<void> setStatus(String doctorId, String s) async =>
      status[doctorId] = s;
  @override
  dynamic noSuchMethod(Invocation i) =>
      throw UnimplementedError('${i.memberName}');
}

class FakeBackend implements BackendFunctionsClient {
  Object? failWith;
  final calls = <String>[];
  @override
  Future<void> provisionReceptionist(
    String email,
    List<String> branchIds,
  ) async {
    calls.add('$email:${branchIds.join(',')}');
    if (failWith != null) throw failWith!;
  }

  @override
  dynamic noSuchMethod(Invocation i) =>
      throw UnimplementedError('${i.memberName}');
}

void main() {
  late FakeDoctors doctors;
  late FakeBackend backend;
  late AdminViewModel vm;
  setUp(() {
    doctors = FakeDoctors();
    backend = FakeBackend();
    vm = AdminViewModel(
      VerificationService(doctors),
      StaffProvisioningService(backend),
    );
  });

  test('approving a pending doctor works', () async {
    await vm.approve('d1');
    expect(doctors.status['d1'], 'approved');
    expect(vm.error, isNull);
  });

  test(
    'an invalid transition (approved -> rejected) is reported, not applied',
    () async {
      await vm.reject('d2');
      expect(doctors.status['d2'], 'approved');
      expect(vm.error, 'failedPrecondition');
    },
  );

  test('provisioning passes the email and branches to the backend', () async {
    await vm.provisionReceptionist('r@x.com', ['b1', 'b2']);
    expect(backend.calls, ['r@x.com:b1,b2']);
    expect(vm.error, isNull);
  });

  test(
    'a non-administrator is refused by the server and the error key says so',
    () async {
      backend.failWith = BackendFailure.fromCode('permission-denied');
      await vm.provisionReceptionist('r@x.com', ['b1']);
      expect(vm.error, 'permissionDenied');
      expect(vm.busy, isFalse);
    },
  );
}
