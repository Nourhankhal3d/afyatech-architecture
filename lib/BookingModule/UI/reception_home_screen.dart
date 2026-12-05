import 'package:flutter/material.dart';

import 'package:afyatech_architecture/BookingModule/UI/branch_bookings_screen.dart';
import 'package:afyatech_architecture/QueueModule/UI/live_dashboard_screen.dart';
import 'package:afyatech_architecture/ReportingModule/UI/daily_report_screen.dart';
import 'package:afyatech_architecture/app/app_colors.dart';
import 'package:afyatech_architecture/app/app_dependencies.dart';
import 'package:afyatech_architecture/app/branch_chooser.dart';
import 'package:afyatech_architecture/app/session.dart';
import 'package:afyatech_architecture/app/widgets.dart';

/// Receptionist dashboard, limited to the branches on the account (FR-116). Patient lookup and
/// reception booking (FR-056) are not available: staff cannot read `users`, so a patient cannot
/// be found (see docs/PHASE3_SCREEN_INVENTORY.md).
class ReceptionHomeScreen extends StatelessWidget {
  const ReceptionHomeScreen({super.key, required this.session});

  final Session session;

  @override
  Widget build(BuildContext context) {
    void open(Widget screen) => Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => screen));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Reception'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Sign out',
            onPressed: AppScope.of(context).auth.signOut,
          ),
        ],
      ),
      body: session.branchIds.isEmpty
          ? const StateView.empty(
              'No branch is assigned to your account. Contact an administrator.',
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _tile(
                  'Today\'s bookings: payment and check-in',
                  Icons.how_to_reg,
                  AppColors.pastelGreen,
                  () => open(
                    BranchChooser(
                      title: 'Choose a branch',
                      onlyIds: session.branchIds,
                      builder: (b) =>
                          BranchBookingsScreen(session: session, branchId: b),
                    ),
                  ),
                ),
                _tile(
                  'Queue',
                  Icons.people,
                  AppColors.pastelBlue,
                  () => open(
                    BranchChooser(
                      title: 'Choose a branch',
                      onlyIds: session.branchIds,
                      builder: (b) =>
                          LiveDashboardScreen(session: session, branchId: b),
                    ),
                  ),
                ),
                _tile(
                  'Daily report',
                  Icons.bar_chart,
                  AppColors.pastelGreen,
                  () => open(DailyReportScreen(session: session)),
                ),
              ],
            ),
    );
  }

  Widget _tile(String title, IconData icon, Color color, VoidCallback onTap) =>
      InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onTap,
        child: AppCard(
          color: color,
          child: Row(
            children: [
              Icon(icon, color: AppColors.darkTeal, size: 30),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: AppColors.textDark,
                  ),
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      );
}
