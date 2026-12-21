import 'package:flutter/material.dart';

import 'package:afyatech_architecture/BookingModule/Data/booking_model.dart';
import 'package:afyatech_architecture/ClinicModule/UI/doctor_profile_screen.dart';
import 'package:afyatech_architecture/ClinicModule/UI/doctor_search_screen.dart';
import 'package:afyatech_architecture/MedicalFileModule/UI/medical_records_screen.dart';
import 'package:afyatech_architecture/NotificationModule/UI/notification_center_screen.dart';
import 'package:afyatech_architecture/QueueModule/UI/queue_status_screen.dart';
import 'package:afyatech_architecture/app/app_colors.dart';
import 'package:afyatech_architecture/app/app_dependencies.dart';
import 'package:afyatech_architecture/app/kit.dart';
import 'package:afyatech_architecture/app/session.dart';
import 'package:afyatech_architecture/app/widgets.dart';

/// Patient home in the existing app's layout: welcome header, search, promo banner, specialties
/// and recommended doctors (both read from the approved doctors), the next appointment as the
/// "Virtual Queue" style card, the medical card, and the bottom navigation.
class PatientHomeScreen extends StatefulWidget {
  const PatientHomeScreen({super.key, required this.session, this.onTab});

  final Session session;

  /// Switches the shell's tab (1 Schedule, 2 Priority, 3 Alerts, 4 Profile).
  final ValueChanged<int>? onTab;

  @override
  State<PatientHomeScreen> createState() => _PatientHomeScreenState();
}

class _PatientHomeScreenState extends State<PatientHomeScreen> {
  Stream<List<Map<String, dynamic>>>? _doctors;
  Stream<List<Booking>>? _bookings;
  Future<Map<String, dynamic>?>? _user;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final d = AppScope.of(context);
    _doctors ??= d.doctors.watchApproved();
    _bookings ??= d.bookings.watchForPatient(widget.session.uid);
    _user ??= d.users.get(widget.session.uid);
  }

  void _open(Widget screen) => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => screen));

  static const _specialtyStyle = <(Color, IconData)>[
    (Color(0xFFFFE5E5), Icons.favorite_border),
    (AppColors.pastelGreen, Icons.child_care),
    (AppColors.pastelPink, Icons.psychology),
    (AppColors.pastelBlue, Icons.visibility),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: StreamBuilder<List<Map<String, dynamic>>>(
          stream: _doctors,
          builder: (context, docs) {
            final doctors = docs.data ?? const <Map<String, dynamic>>[];
            return FutureBuilder<Map<String, dynamic>?>(
              future: _user,
              builder: (context, user) {
                final name =
                    (user.data?['name'] as String?) ??
                    widget.session.email ??
                    'Patient';
                final counts = <String, int>{};
                for (final d in doctors) {
                  final s = (d['specialty'] as String?)?.trim() ?? '';
                  if (s.isNotEmpty) counts[s] = (counts[s] ?? 0) + 1;
                }
                final specialties = counts.entries.toList();
                return ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    WelcomeHeader(
                      name: name,
                      onBell: () => widget.onTab != null
                          ? widget.onTab!(3)
                          : _open(
                              NotificationCenterScreen(
                                userId: widget.session.uid,
                              ),
                            ),
                    ),
                    const SizedBox(height: 16),
                    SearchBar24(
                      onTap: () =>
                          _open(DoctorSearchScreen(session: widget.session)),
                    ),
                    const SizedBox(height: 16),
                    _PromoBanner(
                      onTap: () =>
                          _open(DoctorSearchScreen(session: widget.session)),
                    ),
                    if (specialties.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      SectionHeader(
                        'Specialties',
                        onSeeAll: () =>
                            _open(DoctorSearchScreen(session: widget.session)),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 120,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          children: [
                            for (final (i, e) in specialties.indexed)
                              GestureDetector(
                                onTap: () => _open(
                                  DoctorSearchScreen(
                                    session: widget.session,
                                    initialQuery: e.key,
                                  ),
                                ),
                                child: Container(
                                  width: 110,
                                  margin: const EdgeInsets.only(right: 12),
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color:
                                        _specialtyStyle[i %
                                                _specialtyStyle.length]
                                            .$1,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(8),
                                        decoration: BoxDecoration(
                                          color: Colors.white.withValues(
                                            alpha: 0.5,
                                          ),
                                          shape: BoxShape.circle,
                                        ),
                                        child: Icon(
                                          _specialtyStyle[i %
                                                  _specialtyStyle.length]
                                              .$2,
                                          color: AppColors.navigationTeal,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        e.key,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: AppColors.navigationTeal,
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      Text(
                                        '${e.value} ${e.value == 1 ? 'doctor' : 'doctors'}',
                                        style: const TextStyle(
                                          color: AppColors.navigationTeal,
                                          fontSize: 10,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                    if (doctors.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      SectionHeader(
                        'Recommended Doctors',
                        onSeeAll: () =>
                            _open(DoctorSearchScreen(session: widget.session)),
                      ),
                      const SizedBox(height: 4),
                      for (final d in doctors.take(3))
                        DoctorTile(
                          name: (d['name'] as String?) ?? 'Doctor',
                          specialty: (d['specialty'] as String?) ?? '',
                          photoUrl: d['photoUrl'] as String?,
                          fee: d['consultationFeePiasters'] is int
                              ? formatMoney(d['consultationFeePiasters'] as int)
                              : null,
                          onTap: () => _open(
                            DoctorProfileScreen(
                              session: widget.session,
                              doctorId: d['id'] as String,
                            ),
                          ),
                        ),
                    ],
                    StreamBuilder<List<Booking>>(
                      stream: _bookings,
                      builder: (context, snap) {
                        final now = DateTime.now();
                        final next = [
                          for (final b in snap.data ?? const <Booking>[])
                            if (b.status == BookingStatus.confirmed &&
                                b.slotStart.isAfter(
                                  now.subtract(const Duration(hours: 4)),
                                ))
                              b,
                        ]..sort((a, b) => a.slotStart.compareTo(b.slotStart));
                        if (next.isEmpty) return const SizedBox.shrink();
                        final b = next.first;
                        return Padding(
                          padding: const EdgeInsets.only(top: 20),
                          child: TealCard(
                            onTap: () => _open(
                              QueueStatusScreen(
                                session: widget.session,
                                booking: b,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      'Virtual Queue',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                      ),
                                    ),
                                    Icon(
                                      Icons.access_time,
                                      color: Colors.white,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                const Text(
                                  'Next appointment',
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 10,
                                  ),
                                ),
                                Text(
                                  formatDateTime(b.slotStart),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 22,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                const Text(
                                  'Tap to check in and follow your place in the queue',
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                    TealCard(
                      color: AppColors.primaryCyan,
                      onTap: () =>
                          _open(MedicalRecordsScreen(session: widget.session)),
                      child: const Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Medical Card',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                                SizedBox(height: 4),
                                Text(
                                  'Tap to view your medical file',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.folder_shared,
                            color: Colors.white,
                            size: 44,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      height: 52,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.error,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(26),
                          ),
                        ),
                        onPressed: () => widget.onTab?.call(2),
                        icon: const Icon(Icons.emergency),
                        label: const Text('Emergency'),
                      ),
                    ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _PromoBanner extends StatelessWidget {
  const _PromoBanner({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      height: 160,
      decoration: BoxDecoration(
        color: AppColors.darkTeal,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: AppColors.darkTeal.withValues(alpha: 0.3),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text(
                    'Book Appointment',
                    style: TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Get Expert Care Today',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Text(
                      'Book Now',
                      style: TextStyle(
                        color: AppColors.darkTeal,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            flex: 2,
            child: Container(
              decoration: const BoxDecoration(
                color: AppColors.burntOrange,
                borderRadius: BorderRadius.only(
                  topRight: Radius.circular(24),
                  bottomRight: Radius.circular(24),
                ),
              ),
              child: const Center(
                child: Icon(
                  Icons.medical_services,
                  size: 56,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
