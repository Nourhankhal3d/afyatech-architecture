import 'package:flutter/material.dart';

import 'package:afyatech_architecture/BookingModule/Data/booking_model.dart';
import 'package:afyatech_architecture/QueueModule/Data/queue_entry_model.dart';
import 'package:afyatech_architecture/QueueModule/Logic/patient_queue_view_model.dart';
import 'package:afyatech_architecture/app/app_colors.dart';
import 'package:afyatech_architecture/app/app_dependencies.dart';
import 'package:afyatech_architecture/app/kit.dart';
import 'package:afyatech_architecture/app/session.dart';
import 'package:afyatech_architecture/app/widgets.dart';

/// Patient check-in and live queue status (FR-066 to FR-069, FR-078, FR-092). Check-in needs the
/// fee to be recorded first (FR-042): a pay-at-clinic booking is checked in by the receptionist
/// after the payment is recorded.
class QueueStatusScreen extends StatefulWidget {
  const QueueStatusScreen({
    super.key,
    required this.session,
    required this.booking,
  });

  final Session session;
  final Booking booking;

  @override
  State<QueueStatusScreen> createState() => _QueueStatusScreenState();
}

class _QueueStatusScreenState extends State<QueueStatusScreen> {
  PatientQueueViewModel? _vm;

  String get _queueId =>
      '${widget.booking.doctorId}_${widget.booking.branchId}';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final d = AppScope.of(context);
    _vm ??= PatientQueueViewModel(
      d.queue,
      d.queueService,
      d.checkIn,
      d.paymentService.isPaid,
    )..listen(_queueId);
  }

  @override
  void dispose() {
    _vm?.dispose();
    super.dispose();
  }

  String _message(String key) => key == 'payment_required'
      ? 'The fee is not recorded yet. Pay online, or ask the receptionist.'
      : errorText(key);

  @override
  Widget build(BuildContext context) {
    final b = widget.booking;
    return Scaffold(
      appBar: AppBar(title: const Text('Live Queue Tracking')),
      body: ListenableBuilder(
        listenable: _vm!,
        builder: (context, _) {
          final vm = _vm!;
          final entry = vm.mine(b.id);
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              AppCard(
                child: Text('Appointment: ${formatDateTime(b.slotStart)}'),
              ),
              if (vm.busy) const LinearProgressIndicator(),
              if (vm.error != null)
                AppCard(
                  child: Text(
                    _message(vm.error!),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              if (entry == null)
                FilledButton(
                  onPressed: vm.busy
                      ? null
                      : () => vm.checkIn(
                          queueId: _queueId,
                          branchId: b.branchId,
                          bookingId: b.id,
                          patientId: widget.session.uid,
                        ),
                  child: const Text('Check in'),
                )
              else
                TealCard(child: _status(entry, vm)),
              if (entry != null) ...[
                const SizedBox(height: 12),
                const AppCard(
                  child: Row(
                    children: [
                      Icon(
                        Icons.location_on_outlined,
                        color: AppColors.darkTeal,
                      ),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Location & Distance: your location is not shared with the app yet, so distance and travel time are not shown.',
                          style: TextStyle(fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ),
                ..._smart(entry, vm),
              ],
              if (entry?.status == QueueEntryStatus.late)
                FilledButton(
                  onPressed: vm.busy ? null : () => vm.decline(b.id),
                  child: const Text('I am not coming'),
                ),
            ],
          );
        },
      ),
    );
  }

  /// Smart notifications derived from the live queue, not stored or pushed.
  List<Widget> _smart(QueueEntryModel e, PatientQueueViewModel vm) {
    final ahead = e.status == QueueEntryStatus.waiting
        ? vm.patientsAhead(e.id)
        : null;
    final lines = <String>[
      if (e.status == QueueEntryStatus.called) 'It is your turn.',
      if (ahead == 0) 'You are next.',
      if (ahead != null && ahead > 0)
        'Only $ahead patient${ahead == 1 ? '' : 's'} left before your turn.',
    ];
    if (lines.isEmpty) return const [];
    return [
      const SectionHeader('Smart Notifications'),
      for (final l in lines)
        AppCard(
          child: Row(
            children: [
              const Icon(
                Icons.notifications_active_outlined,
                color: AppColors.burntOrange,
              ),
              const SizedBox(width: 12),
              Expanded(child: Text(l)),
            ],
          ),
        ),
    ];
  }

  Widget _status(QueueEntryModel e, PatientQueueViewModel vm) {
    final eta = vm.estimatedEntry(e.id);
    Widget line(String text) =>
        Text(text, style: const TextStyle(color: Colors.white, fontSize: 13));
    return switch (e.status) {
      QueueEntryStatus.waiting => Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const Text(
            'Your Queue Number',
            style: TextStyle(color: Colors.white70, fontSize: 13),
          ),
          Text(
            '${vm.positionOf(e.id) ?? '-'}',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 56,
              fontWeight: FontWeight.bold,
            ),
          ),
          line('Patients ahead: ${vm.patientsAhead(e.id) ?? '-'}'),
          if (eta != null) line('Expected around: ${formatDateTime(eta)}'),
        ],
      ),
      QueueEntryStatus.called => const Text(
        'It is your turn. Please go in.',
        style: TextStyle(
          color: Colors.white,
          fontSize: 18,
          fontWeight: FontWeight.bold,
        ),
      ),
      QueueEntryStatus.late => line(
        'You were marked late. Tell the receptionist you are at the clinic, or decline.',
      ),
      QueueEntryStatus.noShow => line(
        'Marked as no-show. Please contact the receptionist.',
      ),
      QueueEntryStatus.removed => line('You were removed from the queue.'),
      QueueEntryStatus.done => line('Visit completed.'),
    };
  }
}
