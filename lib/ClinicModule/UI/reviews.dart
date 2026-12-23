import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'package:afyatech_architecture/ClinicModule/Logic/rating_service.dart';
import 'package:afyatech_architecture/app/app_colors.dart';
import 'package:afyatech_architecture/app/app_dependencies.dart';
import 'package:afyatech_architecture/app/kit.dart';
import 'package:afyatech_architecture/app/widgets.dart';

/// Average and count of a doctor's ratings, or null when there are none.
({double average, int count})? summarize(List<Map<String, dynamic>> reviews) {
  final scores = [
    for (final r in reviews)
      if (r['score'] is num) (r['score'] as num).toInt(),
  ];
  if (scores.isEmpty) return null;
  return (
    average: scores.reduce((a, b) => a + b) / scores.length,
    count: scores.length,
  );
}

DateTime? _created(Map<String, dynamic> r) =>
    r['createdAt'] is Timestamp ? (r['createdAt'] as Timestamp).toDate() : null;

/// Newest first; ratings written before dates existed go last.
List<Map<String, dynamic>> newestFirst(List<Map<String, dynamic>> reviews) =>
    [...reviews]..sort((a, b) {
      final x = _created(a), y = _created(b);
      if (x == null && y == null) return 0;
      if (x == null) return 1;
      if (y == null) return -1;
      return y.compareTo(x);
    });

class Stars extends StatelessWidget {
  const Stars(this.score, {super.key, this.size = 14});

  final double score;
  final double size;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var i = 1; i <= 5; i++)
        Icon(
          i <= score.round() ? Icons.star : Icons.star_border,
          size: size,
          color: AppColors.burntOrange,
        ),
    ],
  );
}

class _ReviewRow extends StatelessWidget {
  const _ReviewRow(this.r);

  final Map<String, dynamic> r;

  static const _m = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  @override
  Widget build(BuildContext context) {
    final d = _created(r);
    final comment = (r['comment'] as String?)?.trim() ?? '';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                (r['patientName'] as String?) ?? 'Verified patient',
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  color: AppColors.darkTeal,
                ),
              ),
              const Spacer(),
              if (d != null)
                Text(
                  '${_m[d.month - 1]} ${d.day}, ${d.year}',
                  style: const TextStyle(
                    color: AppColors.textLight,
                    fontSize: 12,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Stars((r['score'] as num).toDouble()),
          if (comment.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(comment, style: const TextStyle(fontSize: 13)),
          ],
        ],
      ),
    );
  }
}

/// "Patient Reviews" card of the doctor profile: real ratings written after completed visits.
class ReviewsCard extends StatelessWidget {
  const ReviewsCard({super.key, required this.doctorId});

  final String doctorId;

  @override
  Widget build(
    BuildContext context,
  ) => FutureBuilder<List<Map<String, dynamic>>>(
    future: AppScope.of(context).clinics.reviewsOf(doctorId),
    builder: (context, snap) {
      final all = newestFirst(snap.data ?? const []);
      final s = summarize(all);
      return AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Text(
                  'Patient Reviews',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: AppColors.navigationTeal,
                    fontSize: 16,
                  ),
                ),
                const Spacer(),
                if (s != null) ...[
                  const Icon(Icons.star, color: AppColors.burntOrange),
                  const SizedBox(width: 4),
                  Text(
                    '${s.average.toStringAsFixed(1)} (${s.count})',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ],
              ],
            ),
            if (snap.hasError)
              Text(errorText(snap.error!))
            else if (!snap.hasData)
              const Padding(
                padding: EdgeInsets.all(12),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (all.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  'No reviews yet. Patients can rate after a completed visit.',
                  style: TextStyle(color: AppColors.textLight),
                ),
              )
            else ...[
              for (final r in all.take(3)) _ReviewRow(r),
              if (all.length > 3)
                OrangeButton(
                  label: 'View all reviews',
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => AllReviewsScreen(reviews: all),
                    ),
                  ),
                ),
            ],
          ],
        ),
      );
    },
  );
}

class AllReviewsScreen extends StatelessWidget {
  const AllReviewsScreen({super.key, required this.reviews});

  final List<Map<String, dynamic>> reviews;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('All reviews')),
    body: ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: reviews.length,
      separatorBuilder: (_, _) => const Divider(),
      itemBuilder: (_, i) => _ReviewRow(reviews[i]),
    ),
  );
}

/// Bottom sheet where a patient rates a completed visit (1 to 5 stars and an optional comment).
Future<bool> rateVisit(
  BuildContext context, {
  required String visitId,
  required String doctorId,
  required String patientId,
  required String patientName,
}) async {
  final ok = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _RateSheet(
      visitId: visitId,
      doctorId: doctorId,
      patientId: patientId,
      patientName: patientName,
    ),
  );
  return ok ?? false;
}

class _RateSheet extends StatefulWidget {
  const _RateSheet({
    required this.visitId,
    required this.doctorId,
    required this.patientId,
    required this.patientName,
  });

  final String visitId, doctorId, patientId, patientName;

  @override
  State<_RateSheet> createState() => _RateSheetState();
}

class _RateSheetState extends State<_RateSheet> {
  int _score = 0;
  final _comment = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      await RatingService(AppScope.of(context).clinics).rate(
        visitId: widget.visitId,
        doctorId: widget.doctorId,
        patientId: widget.patientId,
        patientName: widget.patientName,
        score: _score,
        comment: _comment.text.trim().isEmpty ? null : _comment.text.trim(),
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        showSnack(context, errorText(e));
      }
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      20,
      20,
      20,
      20 + MediaQuery.of(context).viewInsets.bottom,
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Rate your visit',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 1; i <= 5; i++)
              IconButton(
                iconSize: 38,
                onPressed: () => setState(() => _score = i),
                icon: Icon(
                  i <= _score ? Icons.star : Icons.star_border,
                  color: AppColors.burntOrange,
                ),
              ),
          ],
        ),
        TextField(
          controller: _comment,
          maxLength: 500,
          maxLines: 3,
          decoration: const InputDecoration(
            hintText: 'Tell others about your visit (optional)',
          ),
        ),
        OrangeButton(
          label: _busy ? 'Saving...' : 'Submit review',
          onPressed: _score == 0 || _busy ? null : _save,
        ),
      ],
    ),
  );
}
