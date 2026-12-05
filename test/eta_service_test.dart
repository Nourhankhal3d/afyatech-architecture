import 'package:flutter_test/flutter_test.dart';

import 'package:afyatech_architecture/ETAModule/External/maps_client.dart';
import 'package:afyatech_architecture/ETAModule/Logic/eta_service.dart';

class _FakeMaps implements MapsClient {
  bool down = false;

  @override
  Future<Duration> travelTime({
    required double fromLat,
    required double fromLng,
    required double toLat,
    required double toLng,
  }) async {
    if (down) throw Exception('maps down');
    return const Duration(minutes: 20);
  }
}

void main() {
  final now = DateTime(2026, 12, 7, 9);
  final maps = _FakeMaps();
  final service = ETAService(maps, now: () => now);

  Future<TravelEstimate> ask(String id) => service.estimate(
    bookingId: id,
    fromLat: 1,
    fromLng: 1,
    toLat: 2,
    toLng: 2,
  );

  test('adds the 10-minute buffer to the travel time', () async {
    final e = await ask('b1');
    expect(e.travelTime, const Duration(minutes: 30));
    expect(e.expectedArrival, now.add(const Duration(minutes: 30)));
    expect(e.approximate, isFalse);
  });

  test(
    'shows the last estimate as approximate when the map provider is down',
    () async {
      await ask('b2');
      maps.down = true;
      final e = await ask('b2');
      expect(e.approximate, isTrue);
      expect(e.travelTime, const Duration(minutes: 30));
    },
  );

  test(
    'fails when the provider is down and there is no earlier estimate',
    () async {
      maps.down = true;
      expect(ask('never-asked'), throwsException);
    },
  );
}
