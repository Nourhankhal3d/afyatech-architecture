import 'dart:math' as math;

/// Result of [SmartEta.predict].
class EtaPrediction {
  const EtaPrediction({
    required this.distanceKm,
    required this.travel,
    required this.expectedTurn,
    required this.leaveAt,
  });

  /// Straight-line distance times the road factor.
  final double distanceKm;

  /// Predicted driving time at the moment of the prediction (no buffer).
  final Duration travel;

  /// When the patient is expected to be called, from the queue.
  final DateTime expectedTurn;

  /// Latest time to leave home: earliest likely turn − travel − buffer. May be in the past ("leave now").
  final DateTime leaveAt;

  bool leaveNow(DateTime now) => !now.isBefore(leaveAt);
}

/// The Smart ETA model behind "Time to Leave Home". It is a transparent statistical model, not a
/// trained network: there is no history of real trips to train on yet.
///
///  1. distance: haversine distance × a road factor (roads are longer than the straight line);
///  2. speed: a time-of-day profile (rush hours are slower, nights are faster);
///  3. wait: patients ahead × the average consultation length;
///  4. calibration: [learn] moves a multiplier toward the observed/predicted ratio, so the model
///     adapts once real trips are recorded. Nothing calls [learn] with real trips yet.
class SmartEta {
  SmartEta({this.calibration = 1.0});

  /// Multiplier learned from real trips; 1.0 means uncalibrated.
  double calibration;

  static const roadFactor = 1.3;
  static const buffer = Duration(minutes: 10);

  /// Average driving speed in km/h by local time (weekend Friday/Saturday as in Egypt).
  static double speedKmh(DateTime t) {
    final h = t.hour;
    final weekend =
        t.weekday == DateTime.friday || t.weekday == DateTime.saturday;
    if (h >= 23 || h < 6) return 50;
    if (!weekend && ((h >= 7 && h < 10) || (h >= 15 && h < 19))) return 20;
    if (h >= 10 && h < 15) return weekend ? 35 : 28;
    return 32;
  }

  static double distanceKm(double lat1, double lng1, double lat2, double lng2) {
    const r = 6371.0;
    double rad(double d) => d * math.pi / 180;
    final dLat = rad(lat2 - lat1);
    final dLng = rad(lng2 - lng1);
    final a =
        math.pow(math.sin(dLat / 2), 2) +
        math.cos(rad(lat1)) *
            math.cos(rad(lat2)) *
            math.pow(math.sin(dLng / 2), 2);
    return 2 * r * math.asin(math.sqrt(a.toDouble()));
  }

  EtaPrediction predict({
    required double fromLat,
    required double fromLng,
    required double toLat,
    required double toLng,
    required int patientsAhead,
    required DateTime now,
    Duration consultation = const Duration(minutes: 15),
    Duration? turnIn,
    Duration? earliestTurnIn,
  }) {
    final km = distanceKm(fromLat, fromLng, toLat, toLng) * roadFactor;
    final minutes = km / speedKmh(now) * 60 * calibration;
    final travel = Duration(seconds: (minutes * 60).round());
    // Trained wait model when given, else patients ahead x consultation length.
    final turn = now.add(turnIn ?? consultation * patientsAhead);
    final earliest = now.add(
      earliestTurnIn ?? turnIn ?? consultation * patientsAhead,
    );
    return EtaPrediction(
      distanceKm: km,
      travel: travel,
      expectedTurn: turn,
      // Leave by the optimistic (25th percentile) turn: arriving early costs a wait, arriving late
      // costs the turn.
      leaveAt: earliest.subtract(travel + buffer),
    );
  }

  /// Moves [calibration] toward actual/predicted (smoothing 0.2, kept within 0.5 to 2).
  void learn({required Duration predicted, required Duration actual}) {
    if (predicted.inSeconds <= 0 || actual.inSeconds <= 0) return;
    final ratio = actual.inSeconds / predicted.inSeconds;
    calibration = (0.8 * calibration + 0.2 * calibration * ratio).clamp(
      0.5,
      2.0,
    );
  }
}
