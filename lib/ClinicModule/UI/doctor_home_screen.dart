import 'package:flutter/material.dart';

import 'package:afyatech_architecture/ClinicModule/UI/schedule_editor_screen.dart';
import 'package:afyatech_architecture/QueueModule/UI/live_dashboard_screen.dart';
import 'package:afyatech_architecture/ReportingModule/UI/daily_report_screen.dart';
import 'package:afyatech_architecture/SubscriptionModule/UI/invoices_screen.dart';
import 'package:afyatech_architecture/SubscriptionModule/UI/subscription_screen.dart';
import 'package:afyatech_architecture/app/app_colors.dart';
import 'package:afyatech_architecture/app/app_dependencies.dart';
import 'package:afyatech_architecture/app/branch_chooser.dart';
import 'package:afyatech_architecture/app/session.dart';
import 'package:afyatech_architecture/app/widgets.dart';

/// Doctor dashboard. Until an administrator approves the account (FR-006 to FR-010) only the
/// verification status is shown; a rejected doctor may resubmit (FR-012).
class DoctorHomeScreen extends StatefulWidget {
  const DoctorHomeScreen({super.key, required this.session});

  final Session session;

  @override
  State<DoctorHomeScreen> createState() => _DoctorHomeScreenState();
}

class _DoctorHomeScreenState extends State<DoctorHomeScreen> {
  int _reload = 0;

  Future<void> _resubmit() async {
    try {
      await AppScope.of(context).verification.resubmit(widget.session.uid);
      if (mounted) setState(() => _reload++);
    } catch (_) {
      if (mounted) showSnack(context, errorText('unknown'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final deps = AppScope.of(context);
    void open(Widget screen) => Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => screen));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Doctor'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Sign out',
            onPressed: deps.auth.signOut,
          ),
        ],
      ),
      body: FutureBuilder<String?>(
        key: ValueKey(_reload),
        future: deps.doctors.getStatus(widget.session.uid),
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done)
            return const StateView.loading();
          if (snap.hasError) return StateView.error(errorText(snap.error!));
          final status = snap.data;
          if (status == 'pending' || status == null) {
            return const StateView.empty(
              'Your account is waiting for verification by an administrator.',
            );
          }
          if (status == 'rejected') {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Your verification was rejected.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _resubmit,
                      child: const Text('Resubmit for verification'),
                    ),
                  ],
                ),
              ),
            );
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _tile(
                'My queue',
                Icons.people,
                AppColors.pastelBlue,
                () => open(
                  BranchChooser(
                    title: 'Choose a branch',
                    builder: (b) => LiveDashboardScreen(
                      session: widget.session,
                      branchId: b,
                    ),
                  ),
                ),
              ),
              _tile(
                'Schedule',
                Icons.calendar_month,
                AppColors.pastelGreen,
                () => open(ScheduleEditorScreen(session: widget.session)),
              ),
              _tile(
                'Daily report',
                Icons.bar_chart,
                AppColors.pastelPink,
                () => open(DailyReportScreen(session: widget.session)),
              ),
              _tile(
                'Subscription',
                Icons.workspace_premium,
                AppColors.pastelBlue,
                () => open(SubscriptionScreen(session: widget.session)),
              ),
              _tile(
                'Invoices',
                Icons.receipt_long,
                AppColors.pastelGreen,
                () => open(InvoicesScreen(session: widget.session)),
              ),
            ],
          );
        },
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
