import 'package:flutter/material.dart';

import 'package:afyatech_architecture/ClinicModule/UI/edit_personal_info_screen.dart';
import 'package:afyatech_architecture/ClinicModule/UI/rewards_screen.dart';
import 'package:afyatech_architecture/IdentityModule/UI/change_password_screen.dart';
import 'package:afyatech_architecture/MedicalFileModule/UI/medical_records_screen.dart';
import 'package:afyatech_architecture/PaymentModule/UI/balance_screen.dart';
import 'package:afyatech_architecture/app/app_colors.dart';
import 'package:afyatech_architecture/app/app_dependencies.dart';
import 'package:afyatech_architecture/app/kit.dart';
import 'package:afyatech_architecture/app/session.dart';
import 'package:afyatech_architecture/app/widgets.dart';

/// My Profile (Phase 3, Flow 8): identity, blood type, Health Rewards, account entries, logout.
/// Support Chatbot and Medical Preferences have no backend and are shown as not available.
class PatientProfileScreen extends StatelessWidget {
  const PatientProfileScreen({super.key, required this.session});

  final Session session;

  @override
  Widget build(BuildContext context) {
    final deps = AppScope.of(context);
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
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
    void soon() => showSnack(context, 'Not available yet.');

    return Scaffold(
      appBar: AppBar(title: const Text('My Profile')),
      body: StreamBuilder<Map<String, dynamic>?>(
        stream: deps.users.watch(session.uid),
        builder: (context, snap) {
          if (snap.hasError) return StateView.error(errorText(snap.error!));
          if (!snap.hasData &&
              snap.connectionState == ConnectionState.waiting) {
            return const StateView.loading();
          }
          final u = snap.data ?? const <String, dynamic>{};
          final name = (u['name'] as String?) ?? session.email ?? 'Patient';
          final blood = u['bloodType'] as String?;
          final points = (u['rewardPoints'] is num)
              ? (u['rewardPoints'] as num).toInt()
              : 0;
          final initials = name
              .trim()
              .split(RegExp(r'\s+'))
              .where((w) => w.isNotEmpty)
              .take(2)
              .map((w) => w[0].toUpperCase())
              .join();
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Center(
                child: Column(
                  children: [
                    CircleAvatar(
                      radius: 44,
                      backgroundColor: AppColors.pastelBlue,
                      child: Text(
                        initials,
                        style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                          color: AppColors.navigationTeal,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      name,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: AppColors.navigationTeal,
                      ),
                    ),
                    Text(
                      'ID: ${session.uid.substring(0, session.uid.length < 8 ? session.uid.length : 8).toUpperCase()}',
                      style: const TextStyle(
                        color: AppColors.textLight,
                        fontSize: 12,
                      ),
                    ),
                    if (blood != null && blood.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: StatusChip(
                          'Blood Type $blood',
                          color: const Color(0xFFFFE5E5),
                        ),
                      ),
                    TextButton(
                      onPressed: () => open(
                        EditPersonalInfoScreen(session: session, user: u),
                      ),
                      child: const Text('Edit Profile'),
                    ),
                  ],
                ),
              ),
              TealCard(
                color: AppColors.navigationTeal,
                onTap: () => open(RewardsScreen(points: points)),
                child: Row(
                  children: [
                    const Icon(Icons.star, color: Colors.white, size: 36),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Health Rewards',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                            ),
                          ),
                          Text(
                            '$points points',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 20,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Text(
                      'Redeem Points',
                      style: TextStyle(color: Colors.white, fontSize: 12),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              row(
                Icons.folder_shared_outlined,
                'My Medical Records',
                () => open(MedicalRecordsScreen(session: session)),
              ),
              row(
                Icons.person_outline,
                'Edit Personal Information',
                () => open(EditPersonalInfoScreen(session: session, user: u)),
              ),
              row(
                Icons.lock_outline,
                'Change Password',
                () => open(const ChangePasswordScreen()),
              ),
              row(
                Icons.account_balance_wallet_outlined,
                'My Wallet',
                () => open(BalanceScreen(session: session)),
              ),
              row(Icons.support_agent, 'Support Chatbot', soon),
              row(Icons.tune, 'Medical Preferences', soon),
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
                label: const Text('Logout'),
                onPressed: deps.auth.signOut,
              ),
            ],
          );
        },
      ),
    );
  }
}
