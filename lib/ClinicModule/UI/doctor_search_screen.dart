import 'package:flutter/material.dart';

import 'package:afyatech_architecture/ClinicModule/UI/doctor_detail_screen.dart';
import 'package:afyatech_architecture/app/app_colors.dart';
import 'package:afyatech_architecture/app/app_dependencies.dart';
import 'package:afyatech_architecture/app/kit.dart';
import 'package:afyatech_architecture/app/session.dart';
import 'package:afyatech_architecture/app/widgets.dart';

/// FR-027 to FR-031: approved doctors, filtered on the device by name or specialty.
/// Rating and price sorting use the real ratings; distance and next-free-slot ranking are not done.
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
  bool _byRating = false;
  Future<Map<String, ({double average, int count})>>? _ratings;
  Stream<List<Map<String, dynamic>>>? _doctors;

  @override
  Widget build(BuildContext context) {
    final deps = AppScope.of(context);
    _ratings ??= deps.clinics.ratingSummaries().catchError(
      (_) => <String, ({double average, int count})>{},
    );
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
            child: Row(
              children: [
                FilterChip(
                  avatar: const Icon(Icons.star_outline, size: 18),
                  label: const Text('Rating'),
                  selected: _byRating,
                  selectedColor: AppColors.primaryCyan,
                  onSelected: (v) => setState(() {
                    _byRating = v;
                    if (v) _byPrice = false;
                  }),
                ),
                const SizedBox(width: 8),
                FilterChip(
                  avatar: const Icon(Icons.attach_money, size: 18),
                  label: const Text('Price'),
                  selected: _byPrice,
                  selectedColor: AppColors.primaryCyan,
                  onSelected: (v) => setState(() {
                    _byPrice = v;
                    if (v) _byRating = false;
                  }),
                ),
              ],
            ),
          ),
          Expanded(
            child: FutureBuilder<Map<String, ({double average, int count})>>(
              future: _ratings,
              builder: (context, rs) {
                final ratings = rs.data ?? const {};
                return StreamList<Map<String, dynamic>>(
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
                    int fee(Map<String, dynamic> d) =>
                        (d['consultationFeePiasters'] as num?)?.toInt() ?? 0;
                    double avg(Map<String, dynamic> d) =>
                        ratings[d['id']]?.average ?? 0;
                    if (_byPrice)
                      found.sort((a, b) => fee(a).compareTo(fee(b)));
                    if (_byRating)
                      found.sort((a, b) => avg(b).compareTo(avg(a)));
                    return found;
                  },
                  emptyText: 'No doctors found.',
                  itemBuilder: (context, d) => _DoctorCard(
                    d: d,
                    rating: ratings[d['id']],
                    onOpen: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => DoctorDetailScreen(
                          session: widget.session,
                          doctorId: d['id'] as String,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// A doctor in the list: photo, name, specialty, rating, fee and a Book button.
class _DoctorCard extends StatelessWidget {
  const _DoctorCard({
    required this.d,
    required this.rating,
    required this.onOpen,
  });

  final Map<String, dynamic> d;
  final ({double average, int count})? rating;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final name = (d['name'] as String?) ?? 'Doctor';
    final fee = d['consultationFeePiasters'] is int
        ? formatMoney(d['consultationFeePiasters'] as int)
        : null;
    return GestureDetector(
      onTap: onOpen,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DoctorAvatar(
              name: name,
              photoUrl: d['photoUrl'] as String?,
              size: 72,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: AppColors.navigationTeal,
                      fontSize: 15,
                    ),
                  ),
                  Text(
                    (d['specialty'] as String?) ?? '',
                    style: const TextStyle(
                      color: AppColors.textLight,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(
                        Icons.star,
                        size: 16,
                        color: AppColors.burntOrange,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        rating == null
                            ? 'New'
                            : '${rating!.average.toStringAsFixed(1)} (${rating!.count})',
                        style: const TextStyle(fontSize: 12),
                      ),
                      if (fee != null) ...[
                        const SizedBox(width: 12),
                        const Icon(
                          Icons.payments_outlined,
                          size: 16,
                          color: AppColors.darkTeal,
                        ),
                        const SizedBox(width: 4),
                        Text(fee, style: const TextStyle(fontSize: 12)),
                      ],
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 36,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.burntOrange,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
                      onPressed: onOpen,
                      child: const Text('Book'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
