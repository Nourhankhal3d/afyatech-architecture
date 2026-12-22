import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:afyatech_architecture/ETAModule/Logic/wait_model.dart';
import 'package:afyatech_architecture/QueueModule/Data/queue_entry_model.dart';

QueueEntryModel e(
  String id, {
  QueueEntryStatus s = QueueEntryStatus.waiting,
  QueueType t = QueueType.regular,
  required DateTime inAt,
  DateTime? called,
}) => QueueEntryModel(
  id: id,
  queueId: 'q',
  branchId: 'b',
  patientId: 'p$id',
  queueType: t,
  status: s,
  checkedInAt: inAt,
  calledAt: called,
);

void main() {
  final model = WaitModel.fromJson(
    File('assets/models/wait_model.json').readAsStringSync(),
  );

  test('Dart predictions equal scikit-learn on the golden vectors', () {
    expect(model.golden, isNotEmpty);
    for (final g in model.golden) {
      final x = [for (final v in g['x'] as List) (v as num).toDouble()];
      for (final q in ['p25', 'p50', 'p75']) {
        expect(model.raw(q, x), closeTo((g[q] as num).toDouble(), 0.01));
      }
    }
  });

  test('more patients ahead means a longer wait', () {
    WaitEstimate at(int ahead) => model.predict(
      WaitFeatures(
        ahead: ahead,
        aheadPriority: 0,
        calledToday: 6,
        gapMean: 14,
        gapLast: 14,
        sinceLastCall: 5,
        hour: 11,
        weekday: 1,
      ).toVector(),
    );
    expect(at(10).p50, greaterThan(at(3).p50));
    expect(at(3).p50, greaterThan(at(0).p50));
  });

  test('estimates are ordered and not negative', () {
    final w = model.predict(
      WaitFeatures(
        ahead: 0,
        aheadPriority: 0,
        calledToday: 0,
        gapMean: 15,
        gapLast: 15,
        sinceLastCall: 0,
        hour: 9,
        weekday: 0,
      ).toVector(),
    );
    expect(w.p25, greaterThanOrEqualTo(0));
    expect(w.p50, greaterThanOrEqualTo(w.p25));
    expect(w.p75, greaterThanOrEqualTo(w.p50));
  });

  test(
    'features come from the live queue: order, priority and the doctor pace',
    () {
      final now = DateTime(2026, 12, 22, 11, 0); // Tuesday
      final all = [
        e(
          'd1',
          s: QueueEntryStatus.done,
          inAt: DateTime(2026, 12, 22, 9, 40),
          called: DateTime(2026, 12, 22, 10, 0),
        ),
        e(
          'd2',
          s: QueueEntryStatus.done,
          inAt: DateTime(2026, 12, 22, 9, 50),
          called: DateTime(2026, 12, 22, 10, 20),
        ),
        e(
          'c',
          s: QueueEntryStatus.called,
          inAt: DateTime(2026, 12, 22, 9, 55),
          called: DateTime(2026, 12, 22, 10, 40),
        ),
        e('p', t: QueueType.priority, inAt: DateTime(2026, 12, 22, 10, 50)),
        e('w1', inAt: DateTime(2026, 12, 22, 10, 10)),
        e('me', inAt: DateTime(2026, 12, 22, 10, 30)),
      ];
      final f = WaitFeatures.from('me', all, now)!;
      expect(f.ahead, 2); // the priority patient and w1
      expect(f.aheadPriority, 1);
      expect(f.calledToday, 3);
      expect(f.gapMean, 20); // calls at 10:00, 10:20, 10:40
      expect(f.sinceLastCall, 20);
      expect(f.weekday, 1); // Tuesday, Monday is 0
      expect(WaitFeatures.from('d1', all, now), isNull); // not waiting
    },
  );
}
