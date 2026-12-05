import 'package:afyatech_architecture/ETAModule/External/maps_client.dart';

class TravelEstimate {
  const TravelEstimate({
    required this.travelTime,
    required this.expectedArrival,
    this.approximate = false,
  });

  /// Travel time including the 10-minute buffer.
  final Duration travelTime;
  final DateTime expectedArrival;

  /// True when the map provider was down and the last estimate is shown (AVAIL-5).
  final bool approximate;
}

class ETAService {
  ETAService(
    this._maps, {
    DateTime Function()? now,
    this.timeout = const Duration(seconds: 3),
  }) : _now = now ?? DateTime.now;

  final MapsClient _maps;
  final DateTime Function() _now;
  final Duration timeout;

  /// FR-062.
  static const buffer = Duration(minutes: 10);

  final _last = <String, TravelEstimate>{};

  /// FR-061 to FR-064. If the map provider fails or is slower than [timeout], the last
  /// estimate for the same booking is returned marked approximate; with none, the error is rethrown.
  Future<TravelEstimate> estimate({
    required String bookingId,
    required double fromLat,
    required double fromLng,
    required double toLat,
    required double toLng,
  }) async {
    try {
      final travel = await _maps
          .travelTime(
            fromLat: fromLat,
            fromLng: fromLng,
            toLat: toLat,
            toLng: toLng,
          )
          .timeout(timeout);
      final total = travel + buffer;
      return _last[bookingId] = TravelEstimate(
        travelTime: total,
        expectedArrival: _now().add(total),
      );
    } catch (_) {
      final last = _last[bookingId];
      if (last == null) rethrow;
      return TravelEstimate(
        travelTime: last.travelTime,
        expectedArrival: last.expectedArrival,
        approximate: true,
      );
    }
  }
}
