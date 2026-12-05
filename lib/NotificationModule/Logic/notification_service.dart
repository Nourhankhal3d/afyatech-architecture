import 'package:afyatech_architecture/NotificationModule/Logic/fallback_policy.dart';

typedef ChannelSender =
    Future<bool> Function({
      required String userId,
      required String title,
      required String body,
    });

typedef LogWriter =
    Future<void> Function({
      required String userId,
      required String channel,
      required bool delivered,
      required int attempt,
    });

class NotificationService {
  NotificationService({
    required this.policy,
    required Map<String, ChannelSender> channels,
    required LogWriter log,
    Future<void> Function(Duration)? wait,
  }) : _channels = channels,
       _log = log,
       _wait = wait ?? ((d) => Future<void>.delayed(d));

  final FallbackPolicy policy;
  final Map<String, ChannelSender> _channels;
  final LogWriter _log;
  final Future<void> Function(Duration) _wait;

  /// Normal alerts use the first channel only. Critical alerts ('your turn', FR-075) fall
  /// back through the whole channel order. Returns true when one channel delivered.
  Future<bool> send({
    required String userId,
    required String title,
    required String body,
    bool critical = false,
  }) async {
    final order = critical ? policy.channelOrder : [policy.channelOrder.first];
    for (final channel in order) {
      final sender = _channels[channel];
      if (sender == null) continue;
      if (await _tryChannel(channel, sender, userId, title, body)) return true;
    }
    return false;
  }

  Future<bool> _tryChannel(
    String channel,
    ChannelSender sender,
    String userId,
    String title,
    String body,
  ) async {
    for (var attempt = 0; attempt <= policy.retryDelays.length; attempt++) {
      if (attempt > 0) await _wait(policy.retryDelays[attempt - 1]);
      var delivered = false;
      try {
        delivered = await sender(userId: userId, title: title, body: body);
      } catch (_) {
        delivered = false;
      }
      await _log(
        userId: userId,
        channel: channel,
        delivered: delivered,
        attempt: attempt + 1,
      );
      if (delivered) return true;
    }
    return false;
  }
}
