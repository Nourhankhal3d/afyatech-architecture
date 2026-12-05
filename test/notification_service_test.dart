import 'package:flutter_test/flutter_test.dart';

import 'package:afyatech_architecture/NotificationModule/Logic/fallback_policy.dart';
import 'package:afyatech_architecture/NotificationModule/Logic/notification_service.dart';

void main() {
  final log = <String>[];

  Future<void> writeLog({
    required String userId,
    required String channel,
    required bool delivered,
    required int attempt,
  }) async => log.add('$channel#$attempt:$delivered');

  Future<bool> failing({
    required String userId,
    required String title,
    required String body,
  }) async => false;
  Future<bool> working({
    required String userId,
    required String title,
    required String body,
  }) async => true;

  NotificationService build(Map<String, ChannelSender> channels) =>
      NotificationService(
        policy: const FallbackPolicy(retryDelays: [Duration(seconds: 1)]),
        channels: channels,
        log: writeLog,
        wait: (_) async {},
      );

  setUp(log.clear);

  test('a critical alert falls back to SMS when push keeps failing', () async {
    final ok = await build({
      'push': failing,
      'sms': working,
    }).send(userId: 'u', title: 't', body: 'b', critical: true);
    expect(ok, isTrue);
    expect(log, ['push#1:false', 'push#2:false', 'sms#1:true']);
  });

  test('a normal alert never uses SMS', () async {
    final ok = await build({
      'push': failing,
      'sms': working,
    }).send(userId: 'u', title: 't', body: 'b');
    expect(ok, isFalse);
    expect(log.any((l) => l.startsWith('sms')), isFalse);
  });

  test('a throwing provider counts as a failed delivery', () async {
    Future<bool> broken({
      required String userId,
      required String title,
      required String body,
    }) async => throw Exception('provider down');
    final ok = await build({
      'push': broken,
      'sms': working,
    }).send(userId: 'u', title: 't', body: 'b', critical: true);
    expect(ok, isTrue);
  });
}
