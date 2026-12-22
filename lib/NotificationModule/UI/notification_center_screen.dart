import 'package:flutter/material.dart';

import 'package:afyatech_architecture/NotificationModule/Data/notification_repository.dart';
import 'package:afyatech_architecture/app/app_colors.dart';
import 'package:afyatech_architecture/app/app_dependencies.dart';
import 'package:afyatech_architecture/app/lang.dart';
import 'package:afyatech_architecture/app/widgets.dart';

/// Alerts (Phase 3, Flow 7): the patient's inbox in English or Arabic (right to left), unread
/// items marked with a dot and the time since arrival. Only appointment confirmations exist as
/// items today; the other designed types render as soon as a backend producer writes them.
class NotificationCenterScreen extends StatefulWidget {
  const NotificationCenterScreen({
    super.key,
    required this.userId,
    this.embedded = false,
  });

  final String userId;

  /// True inside the patient shell, which already has the bottom navigation.
  final bool embedded;

  @override
  State<NotificationCenterScreen> createState() =>
      _NotificationCenterScreenState();
}

class _NotificationCenterScreenState extends State<NotificationCenterScreen> {
  Stream<List<PatientNotification>>? _stream;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final d = AppScope.of(context);
    _stream ??= d.inbox.watchFor(widget.userId);
  }

  static (IconData, Color, String, String, String, String) _look(String type) =>
      switch (type) {
        'appointment_confirmed' => (
          Icons.check_circle_outline,
          AppColors.navigationTeal,
          'Appointment Confirmed',
          'تم تأكيد الموعد',
          'Your appointment has been confirmed.',
          'تم تأكيد موعدك بنجاح.',
        ),
        'lab_result' => (
          Icons.science_outlined,
          AppColors.primaryCyan,
          'Lab Result Ready',
          'نتيجة التحليل جاهزة',
          'Your lab result is ready.',
          'نتيجة التحليل الخاصة بك جاهزة.',
        ),
        'turn_near' => (
          Icons.access_time,
          AppColors.burntOrange,
          'Your Turn Is Near',
          'دورك قريب',
          'Only a few patients are left before your turn.',
          'تبقى عدد قليل من المرضى قبل دورك.',
        ),
        'leave_now' => (
          Icons.directions_car_outlined,
          AppColors.burntOrange,
          'Time to Leave',
          'حان وقت الخروج',
          'Leave now to reach the clinic for your turn.',
          'اخرجي الآن لتصلي إلى العيادة في موعد دورك.',
        ),
        'prescription' => (
          Icons.medication_outlined,
          AppColors.darkTeal,
          'New Prescription',
          'وصفة طبية جديدة',
          'A new prescription was added to your file.',
          'تمت إضافة وصفة طبية جديدة إلى ملفك.',
        ),
        'offer' => (
          Icons.local_offer_outlined,
          AppColors.burntOrange,
          'Special Offer',
          'عرض خاص',
          'A new offer is available for you.',
          'يوجد عرض جديد لك.',
        ),
        'reminder' => (
          Icons.alarm,
          AppColors.primaryCyan,
          'Appointment Reminder',
          'تذكير بالموعد',
          'You have an appointment coming up.',
          'لديك موعد قريب.',
        ),
        _ => (
          Icons.notifications_none,
          AppColors.textLight,
          'Notification',
          'إشعار',
          '',
          '',
        ),
      };

  @override
  Widget build(BuildContext context) => LangBuilder(
    builder: (context, ar) => Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: !widget.embedded,
        title: Text(AppLang.t('Alerts', 'التنبيهات')),
        actions: [
          TextButton(
            onPressed: () => AppLang.arabic.value = !ar,
            child: Text(ar ? 'English' : 'العربية'),
          ),
        ],
      ),
      body: StreamBuilder<List<PatientNotification>>(
        stream: _stream,
        builder: (context, snap) {
          if (snap.hasError) return StateView.error(errorText(snap.error!));
          if (!snap.hasData) return const StateView.loading();
          final items = snap.data!;
          if (items.isEmpty) {
            return StateView.empty(
              AppLang.t('No notifications yet.', 'لا توجد إشعارات بعد.'),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, i) {
              final n = items[i];
              final (icon, color, tEn, tAr, bEn, bAr) = _look(n.type);
              return GestureDetector(
                onTap: n.read
                    ? null
                    : () => AppScope.of(context).inbox.markRead(n.id),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CircleAvatar(
                        backgroundColor: color.withValues(alpha: 0.15),
                        child: Icon(icon, color: color),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              ar ? tAr : tEn,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: AppColors.textDark,
                              ),
                            ),
                            if (bEn.isNotEmpty)
                              Text(
                                ar ? bAr : bEn,
                                style: const TextStyle(
                                  color: AppColors.textLight,
                                  fontSize: 13,
                                ),
                              ),
                            const SizedBox(height: 6),
                            Text(
                              timeAgo(n.createdAt),
                              style: const TextStyle(
                                color: AppColors.textLight,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (!n.read)
                        const Icon(
                          Icons.circle,
                          size: 10,
                          color: AppColors.burntOrange,
                        ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    ),
  );
}
