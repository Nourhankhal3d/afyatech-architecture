import 'package:flutter/material.dart';

import 'package:afyatech_architecture/ClinicModule/UI/doctor_profile_screen.dart';
import 'package:afyatech_architecture/app/app_dependencies.dart';
import 'package:afyatech_architecture/app/session.dart';
import 'package:afyatech_architecture/app/widgets.dart';

/// FR-027 to FR-031: approved doctors, filtered on the device by name or specialty.
/// Ranking by rating and next free slot (PERF-US1) is not done: ratings have no Security Rules.
class DoctorSearchScreen extends StatefulWidget {
  const DoctorSearchScreen({super.key, required this.session});

  final Session session;

  @override
  State<DoctorSearchScreen> createState() => _DoctorSearchScreenState();
}

class _DoctorSearchScreenState extends State<DoctorSearchScreen> {
  String _q = '';
  Stream<List<Map<String, dynamic>>>? _doctors;

  @override
  Widget build(BuildContext context) {
    final deps = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Find a doctor')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Name or specialty',
              ),
              onChanged: (v) => setState(() => _q = v.trim().toLowerCase()),
            ),
          ),
          Expanded(
            child: StreamList<Map<String, dynamic>>(
              stream: _doctors ??= deps.doctors.watchApproved(),
              transform: (all) => [
                for (final d in all)
                  if (_q.isEmpty ||
                      '${d['name'] ?? ''} ${d['specialty'] ?? ''}'
                          .toLowerCase()
                          .contains(_q))
                    d,
              ],
              emptyText: 'No doctors found.',
              itemBuilder: (context, d) => InkWell(
                borderRadius: BorderRadius.circular(24),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => DoctorProfileScreen(
                      session: widget.session,
                      doctorId: d['id'] as String,
                    ),
                  ),
                ),
                child: AppCard(
                  child: Row(
                    children: [
                      const CircleAvatar(child: Icon(Icons.person)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              (d['name'] as String?) ?? 'Doctor',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              (d['specialty'] as String?) ?? '',
                              style: const TextStyle(fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      if (d['consultationFeePiasters'] is int)
                        Text(formatMoney(d['consultationFeePiasters'] as int)),
                    ],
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
