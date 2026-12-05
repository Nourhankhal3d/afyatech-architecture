import 'package:afyatech_architecture/ClinicModule/Data/slot_repository.dart';

class ScheduleService {
  ScheduleService(this._slots);

  final SlotRepository _slots;

  /// FR-027 and FR-028: splits a session into complete slots only,
  /// without a shorter final slot.
  List<TimeRange> splitSession(
    DateTime start,
    DateTime end,
    Duration slotDuration,
  ) {
    if (slotDuration <= Duration.zero) {
      throw ArgumentError.value(
        slotDuration,
        'slotDuration',
        'must be positive',
      );
    }
    final slots = <TimeRange>[];
    for (
      var s = start;
      !s.add(slotDuration).isAfter(end);
      s = s.add(slotDuration)
    ) {
      slots.add((start: s, end: s.add(slotDuration)));
    }
    return slots;
  }

  /// Splits the session and stores the slots. Returns the number of slots in the session.
  Future<int> generateSlots({
    required String doctorId,
    required String branchId,
    required DateTime sessionStart,
    required DateTime sessionEnd,
    required Duration slotDuration,
  }) async {
    final slots = splitSession(sessionStart, sessionEnd, slotDuration);
    await _slots.saveAll(doctorId, branchId, slots);
    return slots.length;
  }
}
