import 'package:flutter_test/flutter_test.dart';

import 'package:afyatech_architecture/SubscriptionModule/Data/invoice_repository.dart';
import 'package:afyatech_architecture/SubscriptionModule/Data/subscription_repository.dart';
import 'package:afyatech_architecture/SubscriptionModule/Logic/subscription_service.dart';

class _Subs implements SubscriptionRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

class _Invoices implements InvoiceRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

void main() {
  final service = SubscriptionService(_Subs(), _Invoices());
  final start = DateTime(2026, 1, 15);

  test('the first three months are free', () {
    final s = Subscription(doctorId: 'd', startDate: start);
    expect(service.statusFor(s, DateTime(2026, 4, 14)), SubscriptionStatus.freePeriod);
  });

  test('access is suspended after the free period without payment', () {
    final s = Subscription(doctorId: 'd', startDate: start);
    expect(service.statusFor(s, DateTime(2026, 4, 15)), SubscriptionStatus.suspended);
  });

  test('a paid month is active and then expires', () {
    final s = Subscription(doctorId: 'd', startDate: start, paidUntil: DateTime(2026, 5, 15));
    expect(service.statusFor(s, DateTime(2026, 5, 1)), SubscriptionStatus.active);
    expect(service.statusFor(s, DateTime(2026, 5, 15)), SubscriptionStatus.suspended);
  });
}
