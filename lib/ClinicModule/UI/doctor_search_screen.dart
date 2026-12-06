import 'package:flutter/material.dart';

import 'package:afyatech_architecture/ClinicModule/UI/doctor_profile_screen.dart';
import 'package:afyatech_architecture/app/app_colors.dart';
import 'package:afyatech_architecture/app/app_dependencies.dart';
import 'package:afyatech_architecture/app/kit.dart';
import 'package:afyatech_architecture/app/session.dart';
import 'package:afyatech_architecture/app/widgets.dart';

/// FR-027 to FR-031: approved doctors, filtered on the device by name or specialty.
/// Ranking by rating and next free slot (PERF-US1) is not done: ratings have no Security Rules.
class DoctorSearchScreen extends StatefulWidget {
  const DoctorSearchScreen({
    super.key,
    required this.session,
    this.initialQuery = '',
  });

  final Session session;
  final String initialQuery;

  @override
  State<DoctorSearchScreen> createState() => _DoctorSearchScreenState();
}

class _DoctorSearchScreenState extends State<DoctorSearchScreen> {
  late String _q = widget.initialQuery.trim().toLowerCase();
  bool _byPrice = false;
  Stream<List<Map<String, dynamic>>>? _doctors;

  @override
  Widget build(BuildContext context) {
    final deps = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Find a doctor')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: SearchBar24(
              hint: 'Search doctor or specialty',
              onChanged: (v) => setState(() => _q = v.trim().toLowerCase()),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Align(
              alignment: Alignment.centerLeft,
              child: FilterChip(
                avatar: const Icon(Icons.attach_money, size: 18),
                label: const Text('Price'),
                selected: _byPrice,
                selectedColor: AppColors.primaryCyan,
                onSelected: (v) => setState(() => _byPrice = v),
              ),
            ),
          ),
          Expanded(
            child: StreamList<Map<String, dynamic>>(
              stream: _doctors ??= deps.doctors.watchApproved(),
              transform: (all) {
                final found = [
                  for (final d in all)
                    if (_q.isEmpty ||
                        '${d['name'] ?? ''} ${d['specialty'] ?? ''}'
                            .toLowerCase()
                            .contains(_q))
                      d,
                ];
                if (_byPrice) {
                  int fee(Map<String, dynamic> d) =>
                      (d['consultationFeePiasters'] as num?)?.toInt() ?? 0;
                  found.sort((a, b) => fee(a).compareTo(fee(b)));
                }
                return found;
              },
              emptyText: 'No doctors found.',
              itemBuilder: (context, d) => DoctorTile(
                name: (d['name'] as String?) ?? 'Doctor',
                specialty: (d['specialty'] as String?) ?? '',
                photoUrl: d['photoUrl'] as String?,
                fee: d['consultationFeePiasters'] is int
                    ? formatMoney(d['consultationFeePiasters'] as int)
                    : null,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => DoctorProfileScreen(
                      session: widget.session,
                      doctorId: d['id'] as String,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
