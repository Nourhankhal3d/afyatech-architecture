import 'package:flutter_test/flutter_test.dart';

import 'package:afyatech_architecture/QueueModule/Data/queue_entry_model.dart';
import 'package:afyatech_architecture/QueueModule/Logic/queue_service.dart';

QueueEntryModel entry(
  String id,
  int minute, {
  QueueType type = QueueType.regular,
  QueueEntryStatus status = QueueEntryStatus.waiting,
  DateTime? calledAt,
}) => QueueEntryModel(
  id: id,
  queueId: 'q',
  branchId: 'b',
  patientId: 'p$id',
  queueType: type,
  status: status,
  checkedInAt: DateTime(2026, 12, 7, 9, minute),
  calledAt: calledAt,
);

void main() {
  const service = QueueService();
  final now = DateTime(2026, 12, 7, 10);

  test('priority patients are served before regular ones', () {
    final all = [
      entry('a', 0),
      entry('b', 5),
      entry('c', 10, type: QueueType.priority),
    ];
    expect(service.waiting(all).map((e) => e.id), ['c', 'a', 'b']);
    expect(service.nextPatient(all)!.id, 'c');
  });

  test('position, patients ahead and estimated entry', () {
    final all = [entry('a', 0), entry('b', 5), entry('c', 10)];
    expect(service.positionOf('c', all), 3);
    expect(service.patientsAhead('c', all), 2);
    expect(
      service.estimatedEntry('c', all, now),
      now.add(const Duration(minutes: 30)),
    );
  });

  test('a patient who is not waiting has no position', () {
    final all = [entry('a', 0, status: QueueEntryStatus.called)];
    expect(service.positionOf('a', all), isNull);
  });

  test('a late patient who confirms goes to the end of the regular queue', () {
    final late = service.markLate(entry('a', 0, type: QueueType.priority));
    final back = service.rejoin(late, now);
    expect(back.status, QueueEntryStatus.waiting);
    expect(back.queueType, QueueType.regular);
    expect(back.checkedInAt, now);
  });

  test('only a late patient can rejoin', () {
    expect(() => service.rejoin(entry('a', 0), now), throwsStateError);
  });

  test('only a receptionist can move a patient to the priority queue', () {
    expect(
      () => service.moveToPriority(
        entry('a', 0),
        reason: 'urgent',
        actorRole: 'doctor',
      ),
      throwsStateError,
    );
    expect(
      service
          .moveToPriority(
            entry('a', 0),
            reason: 'urgent',
            actorRole: 'receptionist',
          )
          .queueType,
      QueueType.priority,
    );
  });

  test('no-show after the allowed time', () {
    final called = entry(
      'a',
      0,
      status: QueueEntryStatus.called,
      calledAt: now,
    );
    expect(
      service.shouldMarkNoShow(called, now.add(const Duration(minutes: 14))),
      isFalse,
    );
    expect(
      service.shouldMarkNoShow(called, now.add(const Duration(minutes: 15))),
      isTrue,
    );
  });
}
