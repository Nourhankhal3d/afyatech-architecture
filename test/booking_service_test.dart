import 'package:flutter_test/flutter_test.dart';

import 'package:afyatech_architecture/BookingModule/Data/booking_model.dart';
import 'package:afyatech_architecture/BookingModule/Data/booking_repository.dart';
import 'package:afyatech_architecture/BookingModule/Logic/booking_service.dart';
import 'package:afyatech_architecture/PaymentModule/External/backend_functions_client.dart';

class FakeRepo implements BookingRepository {
  final held = <Booking>[];
  final cancelled = <String>[];
  @override
  String newId() => 'b${held.length + 1}';
  @override
  Future<void> holdSlot(Booking b) async => held.add(b);
  @override
  Future<void> cancel(String bookingId) async => cancelled.add(bookingId);
  @override
  dynamic noSuchMethod(Invocation i) =>
      throw UnimplementedError('${i.memberName}');
}

class FakeBackend implements BackendFunctionsClient {
  final clinicCalls = <String>[];
  @override
  Future<void> choosePayAtClinic(String bookingId) async =>
      clinicCalls.add(bookingId);
  @override
  dynamic noSuchMethod(Invocation i) =>
      throw UnimplementedError('${i.memberName}');
}

void main() {
  final slot = DateTime.utc(2026, 12, 7, 10);

  test(
    'online booking only holds the slot; it never confirms client-side',
    () async {
      final repo = FakeRepo();
      final backend = FakeBackend();
      final b = await BookingService(repo, backend).startOnlineBooking(
        patientId: 'p',
        doctorId: 'd',
        branchId: 'br',
        slotId: 's',
        slotStart: slot,
      );
      expect(b.status, BookingStatus.paymentPending);
      expect(repo.held, hasLength(1));
      expect(backend.clinicCalls, isEmpty);
    },
  );

  test(
    'reception booking is confirmed by the backend, not by a client write',
    () async {
      final repo = FakeRepo();
      final backend = FakeBackend();
      final b = await BookingService(repo, backend).createReceptionBooking(
        patientId: 'p',
        doctorId: 'd',
        branchId: 'br',
        slotId: 's',
        slotStart: slot,
      );
      expect(backend.clinicCalls, [b.id]);
    },
  );

  test('pay at clinic goes through the backend', () async {
    final backend = FakeBackend();
    await BookingService(FakeRepo(), backend).confirmPayAtClinic('b9');
    expect(backend.clinicCalls, ['b9']);
  });
}
