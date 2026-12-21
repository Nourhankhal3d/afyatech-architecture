import 'package:flutter_test/flutter_test.dart';

import 'package:afyatech_architecture/app/lang.dart';

void main() {
  tearDown(() => AppLang.arabic.value = false);

  test('timeAgo in English', () {
    final now = DateTime(2026, 1, 1, 12);
    expect(
      timeAgo(now.subtract(const Duration(seconds: 10)), now: now),
      'Just now',
    );
    expect(
      timeAgo(now.subtract(const Duration(minutes: 5)), now: now),
      '5 min ago',
    );
    expect(
      timeAgo(now.subtract(const Duration(hours: 3)), now: now),
      '3 h ago',
    );
    expect(timeAgo(now.subtract(const Duration(days: 2)), now: now), '2 d ago');
  });

  test('timeAgo and t() follow the chosen language', () {
    AppLang.arabic.value = true;
    final now = DateTime(2026, 1, 1, 12);
    expect(
      timeAgo(now.subtract(const Duration(minutes: 5)), now: now),
      'منذ 5 دقيقة',
    );
    expect(AppLang.t('Home', 'الرئيسية'), 'الرئيسية');
  });
}
