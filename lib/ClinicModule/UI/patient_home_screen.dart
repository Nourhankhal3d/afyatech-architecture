import 'package:flutter/material.dart';

import 'package:afyatech_architecture/BookingModule/UI/my_bookings_screen.dart';
import 'package:afyatech_architecture/ClinicModule/UI/doctor_search_screen.dart';
import 'package:afyatech_architecture/MedicalFileModule/UI/medical_file_screen.dart';
import 'package:afyatech_architecture/NotificationModule/UI/notification_center_screen.dart';
import 'package:afyatech_architecture/PaymentModule/UI/balance_screen.dart';
import 'package:afyatech_architecture/app/app_colors.dart';
import 'package:afyatech_architecture/app/app_dependencies.dart';
import 'package:afyatech_architecture/app/session.dart';
import 'package:afyatech_architecture/app/widgets.dart';

/// Patient dashboard: every entry opens a screen that reads and writes through the existing
/// services and the Cloud Functions.
class PatientHomeScreen extends StatelessWidget {
  const PatientHomeScreen({super.key, required this.session});

  final Session session;

  @override
  Widget build(BuildContext context) {
    void open(Widget screen) => Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => screen));
    return Scaffold(
      appBar: AppBar(
        title: const Text('AfyaTech'),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout),
            onPressed: AppScope.of(context).auth.signOut,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _Tile(
            'Find a doctor',
            'Search and book',
            Icons.search,
            AppColors.pastelBlue,
            () => open(DoctorSearchScreen(session: session)),
          ),
          _Tile(
            'My bookings',
            'Upcoming, history, check-in, cancel',
            Icons.event,
            AppColors.pastelGreen,
            () => open(MyBookingsScreen(session: session)),
          ),
          _Tile(
            'Balance and refunds',
            'Account balance and refund requests',
            Icons.account_balance_wallet,
            AppColors.pastelPink,
            () => open(BalanceScreen(session: session)),
          ),
          _Tile(
            'Medical file',
            'Your records',
            Icons.folder_shared,
            AppColors.pastelBlue,
            () => open(
              MedicalFileScreen(session: session, patientId: session.uid),
            ),
          ),
          _Tile(
            'Notifications',
            'Alerts',
            Icons.notifications,
            AppColors.pastelGreen,
            () => open(const NotificationCenterScreen()),
          ),
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile(this.title, this.subtitle, this.icon, this.color, this.onTap);

  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(24),
    onTap: onTap,
    child: AppCard(
      color: color,
      child: Row(
        children: [
          Icon(icon, color: AppColors.darkTeal, size: 32),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: AppColors.textDark,
                  ),
                ),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textLight,
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right),
        ],
      ),
    ),
  );
}
