import 'package:flutter/material.dart';

import 'package:afyatech_architecture/BookingModule/UI/my_bookings_screen.dart';
import 'package:afyatech_architecture/NotificationModule/UI/notification_center_screen.dart';
import 'package:afyatech_architecture/PaymentModule/UI/balance_screen.dart';
import 'package:afyatech_architecture/app/app_colors.dart';
import 'package:afyatech_architecture/app/app_dependencies.dart';
import 'package:afyatech_architecture/app/kit.dart';
import 'package:afyatech_architecture/app/session.dart';

/// Profile tab: the patient's account, with the entries that have a backend (bookings, balance and
/// refunds, notifications) and sign out. Personal-info editing has no requirement and is not here.
class PatientProfileScreen extends StatelessWidget {
  const PatientProfileScreen({super.key, required this.session, this.name});

  final Session session;
  final String? name;

  @override
  Widget build(BuildContext context) {
    void open(Widget screen) => Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => screen));
    Widget row(IconData icon, String title, VoidCallback onTap) => Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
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
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: AppColors.pastelBlue,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: AppColors.navigationTeal),
        ),
        title: Text(
          title,
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            color: AppColors.textDark,
          ),
        ),
        trailing: const Icon(Icons.chevron_right, color: AppColors.textLight),
        onTap: onTap,
      ),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Center(
            child: Column(
              children: [
                const CircleAvatar(
                  radius: 44,
                  backgroundColor: AppColors.pastelBlue,
                  child: Icon(
                    Icons.person,
                    size: 48,
                    color: AppColors.navigationTeal,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  name ?? session.email ?? 'Patient',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppColors.navigationTeal,
                  ),
                ),
                if (session.email != null)
                  Text(
                    session.email!,
                    style: const TextStyle(color: AppColors.textLight),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          row(
            Icons.event,
            'My bookings',
            () => open(MyBookingsScreen(session: session)),
          ),
          row(
            Icons.account_balance_wallet_outlined,
            'Balance and refunds',
            () => open(BalanceScreen(session: session)),
          ),
          row(
            Icons.notifications_none,
            'Notifications',
            () => open(const NotificationCenterScreen()),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.error,
              side: const BorderSide(color: AppColors.error),
              minimumSize: const Size.fromHeight(52),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(30),
              ),
            ),
            icon: const Icon(Icons.logout),
            label: const Text('Log out'),
            onPressed: () {
              AppScope.of(context).auth.signOut();
              Navigator.of(context).popUntil((r) => r.isFirst);
            },
          ),
        ],
      ),
      bottomNavigationBar: AppBottomNav(
        selected: 2,
        onTap: (i) {
          if (i != 2) Navigator.of(context).maybePop(i);
        },
      ),
    );
  }
}
