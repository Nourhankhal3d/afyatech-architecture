import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'package:afyatech_architecture/ClinicModule/UI/reviews.dart';
import 'package:afyatech_architecture/app/app_colors.dart';
import 'package:afyatech_architecture/app/app_dependencies.dart';
import 'package:afyatech_architecture/app/doctor_name.dart';
import 'package:afyatech_architecture/app/kit.dart';
import 'package:afyatech_architecture/app/session.dart';
import 'package:afyatech_architecture/app/widgets.dart';

/// My Medical Records (Phase 3, Flow 6). Prescriptions and history come from the patient's own
/// visits. Lab tests, X-rays and surgical appointments have no data source in the backend yet, and
/// uploading or downloading files needs a file picker and Storage rules that do not exist, so
/// those parts say so instead of pretending.
class MedicalRecordsScreen extends StatefulWidget {
  const MedicalRecordsScreen({super.key, required this.session});

  final Session session;

  @override
  State<MedicalRecordsScreen> createState() => _MedicalRecordsScreenState();
}

class _MedicalRecordsScreenState extends State<MedicalRecordsScreen> {
  Stream<List<Map<String, dynamic>>>? _visits;
  int _tab = 0;
  String _query = '';

  static const _tabs = [
    'Prescriptions',
    'Lab Tests',
    'X-Rays & Images',
    'Medical History',
    'Surgical Appointments',
  ];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _visits ??= AppScope.of(context).visits.watchForPatient(widget.session.uid);
  }

  static String _date(Map<String, dynamic> v) {
    final t = (v['completedAt'] ?? v['startedAt']) as Timestamp?;
    if (t == null) return '';
    final d = t.toDate();
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('My Medical Records')),
    body: Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: SearchBar24(
            hint: 'Search records',
            onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
          ),
        ),
        SizedBox(
          height: 44,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                for (final (i, t) in _tabs.indexed)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: ChoiceChip(
                      label: Text(t),
                      selected: _tab == i,
                      selectedColor: AppColors.burntOrange,
                      labelStyle: TextStyle(
                        color: _tab == i ? Colors.white : AppColors.textDark,
                      ),
                      onSelected: (_) => setState(() => _tab = i),
                    ),
                  ),
              ],
            ),
          ),
        ),
        Expanded(child: _body()),
        _quickUpload(),
      ],
    ),
  );

  Widget _body() {
    if (_tab == 1 || _tab == 2 || _tab == 4) {
      return StateView.empty(
        'No ${_tabs[_tab].toLowerCase()} are available yet. They will appear here once the clinic adds them.',
      );
    }
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: _visits,
      builder: (context, snap) {
        if (snap.hasError) return StateView.error(errorText(snap.error!));
        if (!snap.hasData) return const StateView.loading();
        final rows = <(Map<String, dynamic>, String, String)>[];
        for (final v in snap.data!) {
          if (_tab == 0) {
            final meds = v['prescription'];
            if (meds is List && meds.isNotEmpty) {
              rows.add((
                v,
                [
                  for (final m in meds)
                    if (m is Map)
                      '${m['name'] ?? ''} ${m['dosage'] ?? ''}'.trim(),
                ].join(', '),
                'Prescription',
              ));
            }
          } else if ((v['diagnosis'] as String?)?.trim().isNotEmpty ?? false) {
            rows.add((v, (v['diagnosis'] as String).trim(), 'Diagnosis'));
          }
        }
        final shown = rows
            .where((r) => _query.isEmpty || r.$2.toLowerCase().contains(_query))
            .toList();
        if (shown.isEmpty) {
          return StateView.empty(
            _tab == 0 ? 'No prescriptions yet.' : 'No medical history yet.',
          );
        }
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            for (final (v, text, kind) in shown) _card(v, text, kind),
          ],
        );
      },
    );
  }

  Widget _card(Map<String, dynamic> v, String text, String kind) {
    final doctorId = v['doctorId'] as String?;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                backgroundColor: AppColors.primaryCyan.withValues(alpha: 0.25),
                child: Icon(
                  kind == 'Prescription'
                      ? Icons.medication_outlined
                      : Icons.description_outlined,
                  color: AppColors.darkTeal,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      kind,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    if (doctorId != null) DoctorName(doctorId),
                    Text(
                      _date(v),
                      style: const TextStyle(
                        color: AppColors.textLight,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.download_outlined),
                onPressed: () => showSnack(
                  context,
                  'Downloading is not available yet.',
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(text, style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Row(
            children: [
              TextButton(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => AlertDialog(
                    title: Text(kind),
                    content: Text(text),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Close'),
                      ),
                    ],
                  ),
                ),
                child: const Text('View Details'),
              ),
              if (doctorId != null && v['id'] is String)
                TextButton.icon(
                  icon: const Icon(Icons.star_outline, size: 18),
                  label: const Text('Rate this visit'),
                  onPressed: () => _rate(v, doctorId),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _rate(Map<String, dynamic> v, String doctorId) async {
    final deps = AppScope.of(context);
    final user = await deps.users.get(widget.session.uid);
    final parts = ((user?['name'] as String?) ?? '').trim().split(RegExp(r'\s+'));
    final name = parts.first.isEmpty
        ? 'Patient'
        : parts.length > 1
        ? '${parts.first} ${parts.last[0]}.'
        : parts.first;
    if (!mounted) return;
    await rateVisit(
      context,
      visitId: v['id'] as String,
      doctorId: doctorId,
      patientId: widget.session.uid,
      patientName: name,
    );
  }

  Widget _quickUpload() => Padding(
    padding: const EdgeInsets.all(16),
    child: Row(
      children: [
        for (final (icon, label) in [
          (Icons.science_outlined, 'Lab Test'),
          (Icons.image_outlined, 'X-Ray'),
          (Icons.description_outlined, 'Document'),
        ])
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: OutlinedButton.icon(
                onPressed: () =>
                    showSnack(context, 'Uploading files is not available yet.'),
                icon: Icon(icon, size: 18),
                label: Text(label, style: const TextStyle(fontSize: 12)),
              ),
            ),
          ),
      ],
    ),
  );
}
