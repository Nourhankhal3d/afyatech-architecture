import 'package:flutter/material.dart';

import 'package:afyatech_architecture/BookingModule/UI/my_bookings_screen.dart';
import 'package:afyatech_architecture/ClinicModule/UI/patient_home_screen.dart';
import 'package:afyatech_architecture/ClinicModule/UI/patient_profile_screen.dart';
import 'package:afyatech_architecture/NotificationModule/UI/notification_center_screen.dart';
import 'package:afyatech_architecture/QueueModule/UI/priority_request_screen.dart';
import 'package:afyatech_architecture/app/app_dependencies.dart';
import 'package:afyatech_architecture/app/kit.dart';
import 'package:afyatech_architecture/app/lang.dart';
import 'package:afyatech_architecture/app/session.dart';

/// The patient's five tabs (Phase 3 final design): Home, Schedule, Priority, Alerts, Profile.
/// Doctors are reached from Home. The labels follow the language chosen on the Alerts tab.
class PatientShell extends StatefulWidget {
  const PatientShell({super.key, required this.session, this.initialTab = 0});

  final Session session;
  final int initialTab;

  @override
  State<PatientShell> createState() => _PatientShellState();
}

class _PatientShellState extends State<PatientShell> {
  late int _tab = widget.initialTab;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_registered) {
      _registered = true;
      AppScope.of(context).push.registerDevice(widget.session.uid);
    }
  }

  bool _registered = false;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: AppLang.arabic,
    builder: (context, ar, _) => Scaffold(
      body: IndexedStack(
        index: _tab,
        children: [
          PatientHomeScreen(
            session: widget.session,
            onTab: (i) => setState(() => _tab = i),
          ),
          MyBookingsScreen(session: widget.session),
          PriorityRequestScreen(session: widget.session),
          NotificationCenterScreen(userId: widget.session.uid, embedded: true),
          PatientProfileScreen(session: widget.session),
        ],
      ),
      bottomNavigationBar: Directionality(
        textDirection: TextDirection.ltr,
        child: AppBottomNav(
          selected: _tab,
          onTap: (i) => setState(() => _tab = i),
          items: [
            (Icons.home, AppLang.t('Home', 'الرئيسية')),
            (Icons.calendar_month_outlined, AppLang.t('Schedule', 'المواعيد')),
            (Icons.priority_high, AppLang.t('Priority', 'الأولوية')),
            (Icons.notifications_none, AppLang.t('Alerts', 'التنبيهات')),
            (Icons.person_outline, AppLang.t('Profile', 'حسابي')),
          ],
        ),
      ),
    ),
  );
}
