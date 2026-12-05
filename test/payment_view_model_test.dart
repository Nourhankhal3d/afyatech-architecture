import 'package:flutter_test/flutter_test.dart';

import 'package:afyatech_architecture/PaymentModule/External/backend_failure.dart';
import 'package:afyatech_architecture/PaymentModule/Logic/payment_service.dart';
import 'package:afyatech_architecture/PaymentModule/Logic/payment_view_model.dart';

class FakeService implements PaymentService {
  Object? failWith;
  final balanceCalls = <String>[];
  PaymentStatus? next = PaymentStatus.paid;

  @override
  Future<int> payWithBalance(String bookingId) async {
    balanceCalls.add(bookingId);
    if (failWith != null) throw failWith!;
    return 30000;
  }

  @override
  Future<PaymentStatus?> statusOf(String bookingId) async => next;

  @override
  dynamic noSuchMethod(Invocation i) =>
      throw UnimplementedError('${i.memberName}');
}

void main() {
  test(
    'balance payment shows the server balance and the server payment status',
    () async {
      final service = FakeService();
      final vm = PaymentViewModel(service);
      await vm.payWithBalance('bk1');
      expect(service.balanceCalls, ['bk1']);
      expect(vm.balancePiasters, 30000);
      expect(vm.status, PaymentStatus.paid);
      expect(vm.error, isNull);
      expect(vm.busy, isFalse);
    },
  );

  test(
    'a refused balance payment surfaces a stable error key and leaves the balance unset',
    () async {
      final service = FakeService()
        ..failWith = BackendFailure.fromCode(
          'failed-precondition',
          'The account balance does not cover the fee',
        );
      final vm = PaymentViewModel(service);
      await vm.payWithBalance('bk1');
      expect(vm.error, 'failedPrecondition');
      expect(vm.balancePiasters, isNull);
      expect(vm.busy, isFalse);
    },
  );

  test('an unauthenticated caller is reported as such', () async {
    final service = FakeService()
      ..failWith = BackendFailure.fromCode('unauthenticated');
    final vm = PaymentViewModel(service);
    await vm.payWithBalance('bk1');
    expect(vm.error, 'unauthenticated');
  });
}
