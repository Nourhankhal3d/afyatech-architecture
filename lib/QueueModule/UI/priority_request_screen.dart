import 'package:flutter/material.dart';

import 'package:afyatech_architecture/BookingModule/Data/booking_model.dart';
import 'package:afyatech_architecture/QueueModule/Data/priority_request_repository.dart';
import 'package:afyatech_architecture/app/app_colors.dart';
import 'package:afyatech_architecture/app/app_dependencies.dart';
import 'package:afyatech_architecture/app/kit.dart';
import 'package:afyatech_architecture/app/session.dart';
import 'package:afyatech_architecture/app/widgets.dart';

/// Priority Medical Request (Phase 3, Flow 5). The patient reports a condition for a confirmed
/// appointment; only a receptionist moves the patient to the priority queue, so this screen
/// shows "Your Request is Now Priority" only once the clinic has recorded that outcome.
class PriorityRequestScreen extends StatefulWidget {
  const PriorityRequestScreen({super.key, required this.session});

  final Session session;

  @override
  State<PriorityRequestScreen> createState() => _PriorityRequestScreenState();
}

class _PriorityRequestScreenState extends State<PriorityRequestScreen> {
  // The design shows "Sudden Weakness" and "Other"; the rest are proposed and need the team's OK.
  static const conditions = [
    'Chest Pain',
    'Difficulty Breathing',
    'Sudden Weakness',
    'Severe Pain',
    'Other',
  ];

  Stream<List<Booking>>? _bookings;
  String? _condition;
  final _text = TextEditingController();
  bool _busy = false;
  bool _showForm = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _bookings ??= AppScope.of(
      context,
    ).bookings.watchForPatient(widget.session.uid);
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  bool get _ready =>
      _condition != null &&
      (_condition != 'Other' || _text.text.trim().isNotEmpty);

  Future<void> _send(Booking b) async {
    setState(() => _busy = true);
    try {
      await AppScope.of(context).priorityRequests.send(
        bookingId: b.id,
        patientId: widget.session.uid,
        doctorId: b.doctorId,
        branchId: b.branchId,
        condition: _condition == 'Other' ? _text.text.trim() : _condition!,
        description: _condition == 'Other' ? '' : _text.text,
      );
      if (mounted) setState(() => _showForm = false);
    } catch (e) {
      if (mounted) showSnack(context, errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Priority Medical Request')),
    body: StreamBuilder<List<Booking>>(
      stream: _bookings,
      builder: (context, snap) {
        if (snap.hasError) return StateView.error(errorText(snap.error!));
        if (!snap.hasData) return const StateView.loading();
        final confirmed =
            snap.data!
                .where((b) => b.status == BookingStatus.confirmed)
                .toList()
              ..sort((a, b) => a.slotStart.compareTo(b.slotStart));
        if (confirmed.isEmpty) {
          return const StateView.empty(
            'You need a confirmed appointment to send a priority request.',
          );
        }
        final b = confirmed.first;
        return StreamBuilder<PriorityRequest?>(
          stream: AppScope.of(context).priorityRequests.watch(b.id),
          builder: (context, req) {
            final r = req.data;
            if (r != null && !_showForm) return _status(r);
            return _form(b);
          },
        );
      },
    ),
  );

  Widget _form(Booking b) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      const Text(
        'What is your condition?',
        style: TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: 18,
          color: AppColors.textDark,
        ),
      ),
      const SizedBox(height: 4),
      const Text(
        'The clinic reviews your request. A receptionist decides whether to move you up the queue.',
        style: TextStyle(color: AppColors.textLight, fontSize: 13),
      ),
      const SizedBox(height: 12),
      for (final c in conditions)
        GestureDetector(
          onTap: () => setState(() => _condition = c),
          child: Container(
            margin: const EdgeInsets.symmetric(vertical: 5),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _condition == c ? AppColors.pastelBlue : Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: _condition == c
                    ? AppColors.navigationTeal
                    : const Color(0xFFE5E5E5),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    c,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                if (_condition == c)
                  const Icon(
                    Icons.check_circle,
                    color: AppColors.navigationTeal,
                  ),
              ],
            ),
          ),
        ),
      if (_condition != null) ...[
        const SizedBox(height: 8),
        TextField(
          controller: _text,
          maxLength: _condition == 'Other' ? 60 : 500,
          maxLines: 3,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: _condition == 'Other'
                ? 'Describe your condition'
                : 'Anything else the doctor should know (optional)',
          ),
        ),
      ],
      const SizedBox(height: 12),
      OrangeButton(
        label: _busy ? 'Sending...' : 'Send Priority Request',
        onPressed: _ready && !_busy ? () => _send(b) : null,
      ),
    ],
  );

  Widget _status(PriorityRequest r) {
    final (title, chip, color, icon) = switch (r.status) {
      'prioritized' => (
        'Your Request is Now Priority',
        'PRIORITY ACTIVE',
        AppColors.navigationTeal,
        Icons.check_circle,
      ),
      'declined' => (
        'Request Not Approved',
        'NOT APPROVED',
        AppColors.error,
        Icons.info_outline,
      ),
      _ => (
        'Request Sent',
        'REQUEST SENT',
        AppColors.burntOrange,
        Icons.hourglass_top,
      ),
    };
    final steps = [
      ('Request received', true),
      (
        'Doctor notified',
        r.status == 'doctorNotified' || r.status == 'prioritized',
      ),
      ('Visit prioritized', r.status == 'prioritized'),
    ];
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Icon(icon, size: 72, color: color),
        const SizedBox(height: 12),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
        ),
        const SizedBox(height: 8),
        Center(child: StatusChip(chip, color: color.withValues(alpha: 0.2))),
        const SizedBox(height: 16),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Reported Condition',
                style: TextStyle(color: AppColors.textLight, fontSize: 12),
              ),
              Text(
                r.condition,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              if (r.description.isNotEmpty) Text(r.description),
            ],
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'Live Updates',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        for (final (label, done) in steps)
          ListTile(
            dense: true,
            leading: Icon(
              done ? Icons.check_circle : Icons.radio_button_unchecked,
              color: done ? AppColors.navigationTeal : AppColors.textLight,
            ),
            title: Text(label),
          ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: () => setState(() {
            _showForm = true;
            _condition = null;
            _text.clear();
          }),
          child: const Text('Return to Request Form'),
        ),
      ],
    );
  }
}
