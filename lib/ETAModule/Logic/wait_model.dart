import 'dart:convert';

import 'package:afyatech_architecture/QueueModule/Data/queue_entry_model.dart';

/// Predicted minutes until the patient is called: [p25] is optimistic, [p75] pessimistic.
class WaitEstimate {
  const WaitEstimate({required this.p25, required this.p50, required this.p75});

  final double p25;
  final double p50;
  final double p75;

  Duration get likely => Duration(seconds: (p50 * 60).round());
  Duration get earliest => Duration(seconds: (p25 * 60).round());
  Duration get latest => Duration(seconds: (p75 * 60).round());
}

/// What the model sees: only things the app can observe in the live queue.
class WaitFeatures {
  const WaitFeatures({
    required this.ahead,
    required this.aheadPriority,
    required this.calledToday,
    required this.gapMean,
    required this.gapLast,
    required this.sinceLastCall,
    required this.hour,
    required this.weekday,
  });

  final int ahead;
  final int aheadPriority;
  final int calledToday;
  final double gapMean;
  final double gapLast;
  final double sinceLastCall;
  final double hour;
  final int weekday;

  /// Same order as `FEATURES` in ml/simulate.py.
  List<double> toVector() => [
    ahead.toDouble(),
    aheadPriority.toDouble(),
    calledToday.toDouble(),
    gapMean,
    gapLast,
    sinceLastCall,
    hour,
    weekday.toDouble(),
  ];

  /// Builds the features of patient [myId] from every entry of one queue, at [now].
  /// Gaps are the times between consecutive calls today (the doctor's real pace, including the
  /// receptionist's click and no-shows), the last five, each capped at 90 minutes.
  static WaitFeatures? from(
    String myId,
    Iterable<QueueEntryModel> all,
    DateTime now, {
    double defaultGap = 15,
  }) {
    final queue = all.toList();
    final waiting =
        queue.where((e) => e.status == QueueEntryStatus.waiting).toList()
          ..sort((a, b) {
            if (a.queueType != b.queueType) {
              return a.queueType == QueueType.priority ? -1 : 1;
            }
            return a.checkedInAt.compareTo(b.checkedInAt);
          });
    final i = waiting.indexWhere((e) => e.id == myId);
    if (i < 0) return null;
    bool today(DateTime t) =>
        t.year == now.year && t.month == now.month && t.day == now.day;
    final calls =
        queue
            .map((e) => e.calledAt)
            .whereType<DateTime>()
            .where((t) => today(t) && !t.isAfter(now))
            .toList()
          ..sort();
    final gaps = <double>[
      for (var k = 0; k + 1 < calls.length; k++)
        (calls[k + 1].difference(calls[k]).inSeconds / 60)
            .clamp(0, 90)
            .toDouble(),
    ];
    final recent = gaps.length > 5 ? gaps.sublist(gaps.length - 5) : gaps;
    final firstIn = queue
        .map((e) => e.checkedInAt)
        .where(today)
        .fold<DateTime?>(null, (a, t) => a == null || t.isBefore(a) ? t : a);
    final anchor = calls.isNotEmpty ? calls.last : (firstIn ?? now);
    return WaitFeatures(
      ahead: i,
      aheadPriority: waiting
          .take(i)
          .where((e) => e.queueType == QueueType.priority)
          .length,
      calledToday: calls.length,
      gapMean: recent.isEmpty
          ? defaultGap
          : recent.reduce((a, b) => a + b) / recent.length,
      gapLast: recent.isEmpty ? defaultGap : recent.last,
      sinceLastCall: (now.difference(anchor).inSeconds / 60)
          .clamp(0, 120)
          .toDouble(),
      hour: now.hour + now.minute / 60,
      // Python weekday: Monday 0 ... Sunday 6. Dart: Monday 1 ... Sunday 7.
      weekday: now.weekday - 1,
    );
  }
}

/// Gradient-boosted trees trained by ml/train.py (scikit-learn), evaluated here without any ML
/// library: each tree is a table of nodes, so a prediction is a walk down 60 small trees.
class WaitModel {
  WaitModel._(this._models, this.report, this.golden);

  factory WaitModel.fromJson(String source) {
    final j = jsonDecode(source) as Map<String, dynamic>;
    final models = <String, _Booster>{
      for (final e in (j['models'] as Map<String, dynamic>).entries)
        e.key: _Booster.fromJson(e.value as Map<String, dynamic>),
    };
    return WaitModel._(
      models,
      Map<String, dynamic>.from(j['report'] as Map),
      List<Map<String, dynamic>>.from(
        (j['golden'] as List).map((g) => Map<String, dynamic>.from(g as Map)),
      ),
    );
  }

  final Map<String, _Booster> _models;

  /// Training source and test-set accuracy recorded by the training script.
  final Map<String, dynamic> report;

  /// Test vectors with scikit-learn's own predictions, used by the unit test.
  final List<Map<String, dynamic>> golden;

  WaitEstimate predict(List<double> x) {
    final p25 = _models['p25']!.predict(x);
    final p50 = _models['p50']!.predict(x);
    final p75 = _models['p75']!.predict(x);
    // Quantile models can cross by a little; keep them ordered and never negative.
    final a = p25 < 0 ? 0.0 : p25;
    final b = p50 < a ? a : p50;
    final c = p75 < b ? b : p75;
    return WaitEstimate(p25: a, p50: b, p75: c);
  }

  double raw(String quantile, List<double> x) => _models[quantile]!.predict(x);
}

class _Booster {
  _Booster(this.init, this.lr, this.trees);

  factory _Booster.fromJson(Map<String, dynamic> j) =>
      _Booster((j['init'] as num).toDouble(), (j['lr'] as num).toDouble(), [
        for (final t in j['trees'] as List)
          _Tree.fromJson(t as Map<String, dynamic>),
      ]);

  final double init;
  final double lr;
  final List<_Tree> trees;

  double predict(List<double> x) {
    var s = init;
    for (final t in trees) {
      s += lr * t.predict(x);
    }
    return s;
  }
}

class _Tree {
  _Tree(this.left, this.right, this.feature, this.threshold, this.value);

  factory _Tree.fromJson(Map<String, dynamic> j) => _Tree(
    List<int>.from(j['l'] as List),
    List<int>.from(j['r'] as List),
    List<int>.from(j['f'] as List),
    [for (final v in j['t'] as List) (v as num).toDouble()],
    [for (final v in j['v'] as List) (v as num).toDouble()],
  );

  final List<int> left, right, feature;
  final List<double> threshold, value;

  double predict(List<double> x) {
    var n = 0;
    while (left[n] != -1) {
      n = x[feature[n]] <= threshold[n] ? left[n] : right[n];
    }
    return value[n];
  }
}
