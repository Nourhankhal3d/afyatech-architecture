import 'package:flutter_test/flutter_test.dart';

import 'package:afyatech_architecture/ClinicModule/Data/slot_repository.dart';
import 'package:afyatech_architecture/ClinicModule/Logic/schedule_service.dart';

class _NoSlots implements SlotRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

void main() {
  final service = ScheduleService(_NoSlots());
  final nine = DateTime(2026, 12, 7, 9);

  test('splits a session into complete slots', () {
    final slots = service.splitSession(
      nine,
      DateTime(2026, 12, 7, 10),
      const Duration(minutes: 20),
    );
    expect(slots.length, 3);
    expect(slots.last.end, DateTime(2026, 12, 7, 10));
  });

  test('creates no shorter final slot', () {
    final slots = service.splitSession(
      nine,
      DateTime(2026, 12, 7, 10),
      const Duration(minutes: 25),
    );
    expect(slots.length, 2);
    expect(slots.last.end, DateTime(2026, 12, 7, 9, 50));
  });

  test('rejects a zero duration', () {
    expect(
      () =>
          service.splitSession(nine, DateTime(2026, 12, 7, 10), Duration.zero),
      throwsArgumentError,
    );
  });
}
