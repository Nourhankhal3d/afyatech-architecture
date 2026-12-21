import 'package:flutter_test/flutter_test.dart';

import 'package:afyatech_architecture/ETAModule/Logic/travel_predictor.dart';

void main() {
  // Smouha to Alexandria Library is about 5 km as the crow flies.
  const clinic = (31.2156, 29.9553);
  const home = (31.2600, 29.9900);
  final weekdayMorning = DateTime(2026, 12, 21, 8); // Monday
  final weekdayNoon = DateTime(2026, 12, 21, 12);
  final night = DateTime(2026, 12, 21, 1);

  test('haversine distance is symmetric and zero for the same point', () {
    expect(SmartEta.distanceKm(1, 1, 1, 1), 0);
    final a = SmartEta.distanceKm(clinic.$1, clinic.$2, home.$1, home.$2);
    final b = SmartEta.distanceKm(home.$1, home.$2, clinic.$1, clinic.$2);
    expect(a, closeTo(b, 1e-9));
    expect(a, greaterThan(4));
    expect(a, lessThan(8));
  });

  EtaPrediction at(DateTime t, {int ahead = 3, SmartEta? m}) =>
      (m ?? SmartEta()).predict(
        fromLat: home.$1,
        fromLng: home.$2,
        toLat: clinic.$1,
        toLng: clinic.$2,
        patientsAhead: ahead,
        now: t,
      );

  test('rush hour is slower than midday, and night is fastest', () {
    expect(at(weekdayMorning).travel, greaterThan(at(weekdayNoon).travel));
    expect(at(weekdayNoon).travel, greaterThan(at(night).travel));
  });

  test('leave time is the turn minus travel minus the buffer', () {
    final p = at(weekdayNoon, ahead: 4);
    expect(p.expectedTurn, weekdayNoon.add(const Duration(minutes: 60)));
    expect(p.leaveAt, p.expectedTurn.subtract(p.travel + SmartEta.buffer));
  });

  test('leaveNow is false early and true once the leave time has passed', () {
    final p = at(weekdayNoon, ahead: 8);
    expect(p.leaveNow(weekdayNoon), isFalse);
    expect(p.leaveNow(p.leaveAt), isTrue);
    expect(at(weekdayNoon, ahead: 0).leaveNow(weekdayNoon), isTrue);
  });

  test(
    'learn moves the calibration toward the observed ratio and stays bounded',
    () {
      final m = SmartEta();
      m.learn(
        predicted: const Duration(minutes: 10),
        actual: const Duration(minutes: 20),
      );
      expect(m.calibration, closeTo(1.2, 1e-9));
      for (var i = 0; i < 100; i++) {
        m.learn(
          predicted: const Duration(minutes: 1),
          actual: const Duration(minutes: 60),
        );
      }
      expect(m.calibration, 2.0);
      expect(at(weekdayNoon, m: m).travel, greaterThan(at(weekdayNoon).travel));
    },
  );
}
