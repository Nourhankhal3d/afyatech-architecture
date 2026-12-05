import 'package:flutter/material.dart';

import 'package:afyatech_architecture/BookingModule/Data/booking_model.dart';
import 'package:afyatech_architecture/QueueModule/Data/queue_entry_model.dart';
import 'package:afyatech_architecture/QueueModule/Logic/patient_queue_view_model.dart';
import 'package:afyatech_architecture/app/app_dependencies.dart';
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
      appBar: AppBar(title: const Text('Queue')),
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
                AppCard(child: _status(entry, vm)),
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

  Widget _status(QueueEntryModel e, PatientQueueViewModel vm) {
    final eta = vm.estimatedEntry(e.id);
    return switch (e.status) {
      QueueEntryStatus.waiting => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'You are waiting',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          Text('Position: ${vm.positionOf(e.id) ?? '-'}'),
          Text('Patients ahead: ${vm.patientsAhead(e.id) ?? '-'}'),
          if (eta != null) Text('Expected around: ${formatDateTime(eta)}'),
        ],
      ),
      QueueEntryStatus.called => const Text(
        'It is your turn. Please go in.',
        style: TextStyle(fontWeight: FontWeight.bold),
      ),
      QueueEntryStatus.late => const Text(
        'You were marked late. Tell the receptionist you are at the clinic, or decline.',
      ),
      QueueEntryStatus.noShow => const Text(
        'Marked as no-show. Please contact the receptionist.',
      ),
      QueueEntryStatus.removed => const Text(
        'You were removed from the queue.',
      ),
      QueueEntryStatus.done => const Text('Visit completed.'),
    };
  }
}
