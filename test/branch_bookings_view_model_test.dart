import 'package:flutter_test/flutter_test.dart';

import 'package:afyatech_architecture/BookingModule/Data/booking_model.dart';
import 'package:afyatech_architecture/BookingModule/Logic/branch_bookings_view_model.dart';
import 'package:afyatech_architecture/PaymentModule/External/backend_failure.dart';
import 'package:afyatech_architecture/PaymentModule/Logic/payment_service.dart';
import 'package:afyatech_architecture/QueueModule/Data/queue_entry_model.dart';
import 'package:afyatech_architecture/QueueModule/Logic/check_in_service.dart';

class FakePayments implements PaymentService {
  bool paid = false;
  Object? failWith;
  final recorded = <String>[];
  @override
  Future<void> recordClinicPayment(String bookingId) async {
    if (failWith != null) throw failWith!;
    recorded.add(bookingId);
    paid = true;
  }

  @override
  Future<bool> isPaid(String bookingId) async => paid;
  @override
  dynamic noSuchMethod(Invocation i) =>
      throw UnimplementedError('${i.memberName}');
}

class FakeCheckIn implements CheckInService {
  final calls = <String>[];
  @override
  Future<QueueEntryModel> checkIn({
    required String queueId,
    required String branchId,
    required String bookingId,
    required String patientId,
    required bool feePaid,
    bool priority = false,
  }) async {
    expect(feePaid, isTrue);
    calls.add('$queueId:$bookingId');
    return QueueEntryModel(
      id: bookingId,
      queueId: queueId,
      branchId: branchId,
      patientId: patientId,
      queueType: QueueType.regular,
      status: QueueEntryStatus.waiting,
      checkedInAt: DateTime.utc(2026),
    );
  }
}

final booking = Booking(
  id: 'bk1',
  patientId: 'p1',
  doctorId: 'd1',
  branchId: 'b1',
  slotId: 's1',
  slotStart: DateTime.utc(2026, 12, 7, 9),
  status: BookingStatus.confirmed,
  source: BookingSource.app,
);

void main() {
  test('check-in is refused until the fee is recorded, then works', () async {
    final pay = FakePayments();
    final checkIn = FakeCheckIn();
    final vm = BranchBookingsViewModel(pay, checkIn);
    await vm.checkIn(booking);
    expect(vm.error, 'payment_required');
    expect(checkIn.calls, isEmpty);
    await vm.recordPayment(booking);
    expect(pay.recorded, ['bk1']);
    await vm.checkIn(booking);
    expect(vm.error, isNull);
    expect(checkIn.calls, ['d1_b1:bk1']);
  });

  test('a refused payment record surfaces the server error', () async {
    final pay = FakePayments()
      ..failWith = BackendFailure.fromCode('permission-denied');
    final vm = BranchBookingsViewModel(pay, FakeCheckIn());
    await vm.recordPayment(booking);
    expect(vm.error, 'permissionDenied');
    expect(vm.busy, isFalse);
  });
}
