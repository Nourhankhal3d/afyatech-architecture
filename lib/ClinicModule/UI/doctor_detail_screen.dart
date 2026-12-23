import 'package:flutter/material.dart';

import 'package:afyatech_architecture/ClinicModule/UI/doctor_profile_screen.dart';
import 'package:afyatech_architecture/ClinicModule/UI/reviews.dart';
import 'package:afyatech_architecture/app/app_colors.dart';
import 'package:afyatech_architecture/app/app_dependencies.dart';
import 'package:afyatech_architecture/app/kit.dart';
import 'package:afyatech_architecture/app/session.dart';
import 'package:afyatech_architecture/app/widgets.dart';

/// Doctor Profile (Phase 3, Flow 2): header with rating and fee, optional profile details, real
/// patient reviews, the next free appointments, and "Book Appointment". Details such as About,
/// Education, Expertise and Languages appear only when the doctor's record has them.
class DoctorDetailScreen extends StatelessWidget {
  const DoctorDetailScreen({
    super.key,
    required this.session,
    required this.doctorId,
  });

  final Session session;
  final String doctorId;

  static String _two(int n) => n.toString().padLeft(2, '0');

  @override
  Widget build(BuildContext context) {
    final deps = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Doctor Profile')),
      body: FutureBuilder<Map<String, dynamic>?>(
        future: deps.doctors.get(doctorId),
        builder: (context, snap) {
          if (snap.hasError) return StateView.error(errorText(snap.error!));
          if (!snap.hasData) return const StateView.loading();
          final d = snap.data!;
          final name = (d['name'] as String?) ?? 'Doctor';
          final fee = d['consultationFeePiasters'] is int
              ? formatMoney(d['consultationFeePiasters'] as int)
              : null;
          List<String> list(String k) => [
            for (final v in (d[k] as List?) ?? const [])
              if (v is String && v.isNotEmpty) v,
          ];
          final expertise = list('expertise'), languages = list('languages');
          final about = (d['bio'] as String?)?.trim() ?? '';
          final education = (d['education'] as String?)?.trim() ?? '';
          final years = d['yearsExperience'];
          Widget label(String t) => Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 4),
            child: Text(
              t,
              style: const TextStyle(color: AppColors.textLight, fontSize: 12),
            ),
          );
          return Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    FutureBuilder<List<Map<String, dynamic>>>(
                      future: deps.clinics.reviewsOf(doctorId),
                      builder: (context, rv) {
                        final s = summarize(rv.data ?? const []);
                        return Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: AppColors.pastelBlue,
                            borderRadius: BorderRadius.circular(24),
                          ),
                          child: Row(
                            children: [
                              DoctorAvatar(
                                name: name,
                                photoUrl: d['photoUrl'] as String?,
                                size: 88,
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      name,
                                      style: const TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                        color: AppColors.navigationTeal,
                                      ),
                                    ),
                                    Text(
                                      (d['specialty'] as String?) ?? '',
                                      style: const TextStyle(
                                        color: AppColors.navigationTeal,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    if (s != null)
                                      Row(
                                        children: [
                                          Stars(s.average),
                                          const SizedBox(width: 6),
                                          Text(
                                            '${s.average.toStringAsFixed(1)} (${s.count})',
                                            style: const TextStyle(
                                              fontSize: 12,
                                            ),
                                          ),
                                        ],
                                      )
                                    else
                                      const Text(
                                        'No reviews yet',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: AppColors.textLight,
                                        ),
                                      ),
                                    if (fee != null) ...[
                                      const SizedBox(height: 10),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 8,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppColors.darkTeal,
                                          borderRadius: BorderRadius.circular(
                                            16,
                                          ),
                                        ),
                                        child: Text(
                                          'Consultation: $fee',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    if (years is int || (d['address'] as String?) != null)
                      AppCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if ((d['address'] as String?) != null)
                              Row(
                                children: [
                                  const Icon(
                                    Icons.location_on_outlined,
                                    color: AppColors.darkTeal,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(child: Text(d['address'] as String)),
                                ],
                              ),
                            if (years is int)
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.workspace_premium_outlined,
                                      color: AppColors.darkTeal,
                                    ),
                                    const SizedBox(width: 10),
                                    Text('$years years exp.'),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    if (about.isNotEmpty ||
                        education.isNotEmpty ||
                        expertise.isNotEmpty ||
                        languages.isNotEmpty)
                      AppCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'About',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: AppColors.navigationTeal,
                                fontSize: 16,
                              ),
                            ),
                            if (about.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text(about),
                            ],
                            if (education.isNotEmpty) ...[
                              label('Education'),
                              Text(education),
                            ],
                            if (expertise.isNotEmpty) ...[
                              label('Expertise'),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  for (final e in expertise)
                                    Chip(
                                      label: Text(
                                        e,
                                        style: const TextStyle(fontSize: 12),
                                      ),
                                      backgroundColor: AppColors.pastelBlue,
                                      side: BorderSide.none,
                                    ),
                                ],
                              ),
                            ],
                            if (languages.isNotEmpty) ...[
                              label('Languages'),
                              Text(languages.join(', ')),
                            ],
                          ],
                        ),
                      ),
                    ReviewsCard(doctorId: doctorId),
                    const SizedBox(height: 16),
                    const SectionHeader('Available Appointments'),
                    const SizedBox(height: 8),
                    StreamBuilder<List<Map<String, dynamic>>>(
                      stream: deps.slots.watchFreeForDoctor(
                        doctorId,
                        DateTime.now(),
                      ),
                      builder: (context, sl) {
                        if (!sl.hasData) return const SizedBox(height: 44);
                        final starts = [
                          for (final s in sl.data!)
                            if (toDate(s['start']) != null) toDate(s['start'])!,
                        ]..sort();
                        if (starts.isEmpty) {
                          return const Text(
                            'No free slots right now.',
                            style: TextStyle(color: AppColors.textLight),
                          );
                        }
                        return SizedBox(
                          height: 44,
                          child: ListView(
                            scrollDirection: Axis.horizontal,
                            children: [
                              for (final t in starts.take(10))
                                Container(
                                  margin: const EdgeInsets.only(right: 10),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                  ),
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(30),
                                    border: Border.all(
                                      color: AppColors.darkTeal,
                                    ),
                                  ),
                                  child: Text(
                                    '${t.day}/${t.month}  ${_two(t.hour)}:${_two(t.minute)}',
                                    style: const TextStyle(
                                      color: AppColors.darkTeal,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: OrangeButton(
                  label: 'Book Appointment',
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => DoctorProfileScreen(
                        session: session,
                        doctorId: doctorId,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
