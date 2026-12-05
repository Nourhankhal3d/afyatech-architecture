import 'package:flutter/material.dart';

import 'package:afyatech_architecture/AuditModule/UI/audit_log_screen.dart';
import 'package:afyatech_architecture/AuditModule/UI/monitoring_screen.dart';
import 'package:afyatech_architecture/ClinicModule/UI/branches_screen.dart';
import 'package:afyatech_architecture/IdentityModule/UI/provision_receptionist_screen.dart';
import 'package:afyatech_architecture/IdentityModule/UI/verification_queue_screen.dart';
import 'package:afyatech_architecture/PaymentModule/UI/refund_requests_screen.dart';
import 'package:afyatech_architecture/ReportingModule/UI/daily_report_screen.dart';
import 'package:afyatech_architecture/app/app_colors.dart';
import 'package:afyatech_architecture/app/app_dependencies.dart';
import 'package:afyatech_architecture/app/session.dart';

/// FR-124 to FR-126: the administrator console. User management, subscription and invoice
/// management and financial overviews are not in the requirements beyond what is listed here, so
/// they are not built (docs/PHASE3_SCREEN_INVENTORY.md).
class AdminConsoleScreen extends StatelessWidget {
  const AdminConsoleScreen({super.key, required this.session});

  final Session session;

  @override
  Widget build(BuildContext context) {
    void open(Widget screen) => Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => screen));
    final tiles = <(String, IconData, Color, Widget)>[
      (
        'Verification queue',
        Icons.verified_user,
        AppColors.pastelBlue,
        const VerificationQueueScreen(),
      ),
      (
        'Add receptionist',
        Icons.person_add,
        AppColors.pastelGreen,
        const ProvisionReceptionistScreen(),
      ),
      (
        'Branches',
        Icons.local_hospital,
        AppColors.pastelPink,
        const BranchesScreen(),
      ),
      (
        'Refund requests',
        Icons.payments,
        AppColors.pastelBlue,
        const RefundRequestsScreen(),
      ),
      (
        'Daily reports',
        Icons.bar_chart,
        AppColors.pastelGreen,
        DailyReportScreen(session: session),
      ),
      (
        'Audit log',
        Icons.fact_check,
        AppColors.pastelPink,
        const AuditLogScreen(),
      ),
      (
        'Monitoring',
        Icons.monitor_heart,
        AppColors.pastelBlue,
        const MonitoringScreen(),
      ),
    ];
    return Scaffold(
      appBar: AppBar(
        title: const Text('Administrator'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Sign out',
            onPressed: AppScope.of(context).auth.signOut,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          for (final t in tiles)
            InkWell(
              borderRadius: BorderRadius.circular(24),
              onTap: () => open(t.$4),
              child: Card(
                color: t.$3,
                margin: const EdgeInsets.symmetric(vertical: 6),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Icon(t.$2, color: AppColors.darkTeal, size: 30),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Text(
                          t.$1,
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
              ),
            ),
        ],
      ),
    );
  }
}
