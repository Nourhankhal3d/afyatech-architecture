import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afyatech_architecture/QueueModule/UI/clinic_checkin_screen.dart'
    show checkInPayload;
import 'package:afyatech_architecture/ClinicModule/UI/reviews.dart';

void main() {
  test('summarize averages real scores and ignores bad rows', () {
    final s = summarize([
      {'score': 5},
      {'score': 4},
      {'comment': 'no score'},
    ])!;
    expect(s.count, 2);
    expect(s.average, 4.5);
  });

  test('summarize returns null when there are no reviews', () {
    expect(summarize(const []), isNull);
  });

  test('newestFirst puts dated reviews first, newest on top', () {
    final old = Timestamp.fromDate(DateTime(2026, 1, 1));
    final recent = Timestamp.fromDate(DateTime(2026, 6, 1));
    final out = newestFirst([
      {'id': 'undated'},
      {'id': 'old', 'createdAt': old},
      {'id': 'new', 'createdAt': recent},
    ]);
    expect([for (final r in out) r['id']], ['new', 'old', 'undated']);
  });

  test('check-in QR payload carries the booking id', () {
    expect(checkInPayload('b7'), 'afya:booking:b7');
  });
}
