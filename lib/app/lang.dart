import 'package:flutter/material.dart';

/// The app is available in English and Arabic (Phase 3 document, Flow 7). The patient chooses
/// the language with the switch on the notifications screen; Arabic lays the screen out right to
/// left. Only the patient screens that have an Arabic version read this.
class AppLang {
  static final ValueNotifier<bool> arabic = ValueNotifier(false);

  static String t(String en, String ar) => arabic.value ? ar : en;
}

/// Rebuilds [builder] when the language changes and sets the text direction.
class LangBuilder extends StatelessWidget {
  const LangBuilder({super.key, required this.builder});

  final Widget Function(BuildContext context, bool arabic) builder;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: AppLang.arabic,
    builder: (context, ar, _) => Directionality(
      textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
      child: builder(context, ar),
    ),
  );
}

/// "5 min ago" / "منذ 5 دقائق".
String timeAgo(DateTime then, {DateTime? now}) {
  final d = (now ?? DateTime.now()).difference(then);
  final ar = AppLang.arabic.value;
  if (d.inMinutes < 1) return ar ? 'الآن' : 'Just now';
  if (d.inMinutes < 60) {
    return ar ? 'منذ ${d.inMinutes} دقيقة' : '${d.inMinutes} min ago';
  }
  if (d.inHours < 24) {
    return ar ? 'منذ ${d.inHours} ساعة' : '${d.inHours} h ago';
  }
  return ar ? 'منذ ${d.inDays} يوم' : '${d.inDays} d ago';
}
