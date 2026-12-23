import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';

import 'package:afyatech_architecture/BookingModule/Data/booking_model.dart';
import 'package:afyatech_architecture/ETAModule/Logic/travel_predictor.dart';
import 'package:afyatech_architecture/ETAModule/Logic/wait_model.dart';
import 'package:afyatech_architecture/ETAModule/UI/location_picker_screen.dart';
import 'package:afyatech_architecture/QueueModule/Data/queue_entry_model.dart';
import 'package:afyatech_architecture/QueueModule/Logic/patient_queue_view_model.dart';
import 'package:afyatech_architecture/QueueModule/UI/clinic_checkin_screen.dart';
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
      appBar: AppBar(
        title: const Text('Live Queue Tracking'),
        actions: [
          IconButton(
            tooltip: 'Check-in code',
            icon: const Icon(Icons.qr_code_2),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => ClinicCheckInScreen(
                  booking: b,
                  checkedIn: _vm!.mine(b.id) != null,
                ),
              ),
            ),
          ),
        ],
      ),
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
                ..._tracking(entry, vm),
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

  LatLng? _home;
  LatLng? _clinic;
  final _model = SmartEta();
  WaitModel? _wait;
  int? _initialAhead;
  int? _alertMinutes;

  /// Saves the trip time so the backend can push "time to leave" (only when it changed).
  void _syncAlert(QueueEntryModel e, EtaPrediction? p) {
    if (p == null) return;
    final m = p.travel.inMinutes + 1;
    if (_alertMinutes == m) return;
    _alertMinutes = m;
    AppScope.of(context).push
        .setLeaveAlert(
          bookingId: e.id,
          patientId: widget.session.uid,
          queueId: e.queueId,
          travelMinutes: m,
        )
        .catchError((_) {});
  }

  @override
  void initState() {
    super.initState();
    rootBundle
        .loadString('assets/models/wait_model.json')
        .then((j) {
          if (mounted) setState(() => _wait = WaitModel.fromJson(j));
        })
        .catchError((_) {});
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final loc = await AppScope.of(context).locations
          .branchLocation(widget.booking.branchId)
          .catchError((_) => null);
      if (mounted && loc != null) {
        setState(() => _clinic = LatLng(loc.lat, loc.lng));
      }
    });
  }

  Future<void> _pick(int ahead) async {
    final c = _clinic;
    if (c == null) return;
    final p = await Navigator.of(context).push<LatLng>(
      MaterialPageRoute(
        builder: (_) => LocationPickerScreen(
          clinic: c,
          model: _model,
          patientsAhead: ahead,
          initial: _home,
        ),
      ),
    );
    if (p != null && mounted) setState(() => _home = p);
  }

  /// The tracking design: queue card, Location & Distance, Smart notifications, how it works.
  List<Widget> _tracking(QueueEntryModel e, PatientQueueViewModel vm) {
    if (e.status != QueueEntryStatus.waiting) {
      return [TealCard(child: _status(e, vm))];
    }
    final ahead = vm.patientsAhead(e.id) ?? 0;
    _initialAhead = (_initialAhead == null || ahead > _initialAhead!)
        ? ahead
        : _initialAhead;
    final progress = _initialAhead == 0 ? 1.0 : 1 - ahead / _initialAhead!;
    final f = _wait == null
        ? null
        : WaitFeatures.from(e.id, vm.entries, DateTime.now());
    final wait = f == null ? null : _wait!.predict(f.toVector());
    final pred = (_home == null || _clinic == null)
        ? null
        : _model.predict(
            fromLat: _home!.latitude,
            fromLng: _home!.longitude,
            toLat: _clinic!.latitude,
            toLng: _clinic!.longitude,
            patientsAhead: ahead,
            now: DateTime.now(),
            turnIn: wait?.likely,
            earliestTurnIn: wait?.earliest,
          );
    _syncAlert(e, pred);
    final leave = pred == null
        ? '-'
        : pred.leaveNow(DateTime.now())
        ? 'Now'
        : '${pred.leaveAt.difference(DateTime.now()).inMinutes} min';
    Widget stat(IconData icon, String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Icon(icon, color: Colors.white70),
          const SizedBox(width: 10),
          Expanded(
            child: Text(label, style: const TextStyle(color: Colors.white)),
          ),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
    Widget note(String text, IconData icon, Color color) => Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Icon(icon, color: Colors.white),
          const SizedBox(width: 12),
          Expanded(
            child: Text(text, style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    final notes = [
      if (ahead == 0)
        note('You are next', Icons.check_circle_outline, AppColors.darkTeal),
      if (ahead > 0 && ahead <= 5)
        note(
          'Only $ahead patient${ahead == 1 ? '' : 's'} left before your turn',
          Icons.error_outline,
          AppColors.burntOrange,
        ),
      if (pred != null && pred.leaveNow(DateTime.now()) && ahead > 0)
        note(
          'You can leave home now',
          Icons.notifications_none,
          AppColors.primaryCyan,
        ),
    ];
    return [
      TealCard(
        color: AppColors.darkTeal,
        child: Column(
          children: [
            const Text(
              'Your Queue Number',
              style: TextStyle(color: Colors.white70),
            ),
            Text(
              '${vm.positionOf(e.id) ?? '-'}',
              style: const TextStyle(color: Colors.white, fontSize: 56),
            ),
            const Divider(color: Colors.white24),
            stat(Icons.groups_outlined, 'Patients ahead', '$ahead'),
            if (wait != null)
              stat(
                Icons.hourglass_bottom,
                'Your turn in',
                '${wait.p50.round()} min',
              ),
            if (wait != null)
              Align(
                alignment: Alignment.centerRight,
                child: Text(
                  'usually ${wait.p25.round()} to ${wait.p75.round()} min',
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ),
            stat(Icons.directions_car_outlined, 'Time to Leave Home', leave),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: progress.clamp(0.0, 1.0),
                minHeight: 8,
                color: AppColors.primaryCyan,
                backgroundColor: Colors.white24,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Text(
                  '$ahead patients ahead',
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
                const Spacer(),
                Text(
                  '${(progress * 100).round()}% complete',
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.location_on_outlined, color: AppColors.darkTeal),
                SizedBox(width: 8),
                Text('Location & Distance'),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              height: 120,
              width: double.infinity,
              decoration: BoxDecoration(
                color: AppColors.pastelBlue.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(16),
              ),
              alignment: Alignment.center,
              child: OutlinedButton.icon(
                onPressed: _clinic == null ? null : () => _pick(ahead),
                icon: const Icon(Icons.map_outlined),
                label: Text(
                  _clinic == null
                      ? 'Clinic location is not set'
                      : _home == null
                      ? 'Choose your location on the map'
                      : 'Change location',
                ),
              ),
            ),
            if (pred != null)
              const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: Text(
                  "We'll send you a notification when it's time to leave.",
                  style: TextStyle(fontSize: 12, color: AppColors.textLight),
                ),
              ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFEAF4FB),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  const CircleAvatar(
                    backgroundColor: AppColors.primaryCyan,
                    child: Icon(Icons.navigation_outlined, color: Colors.white),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _kv(
                      'Distance to Clinic',
                      pred == null
                          ? '-'
                          : '${pred.distanceKm.toStringAsFixed(1)} km',
                    ),
                  ),
                  Expanded(
                    child: _kv(
                      'Travel Time',
                      pred == null ? '-' : '${pred.travel.inMinutes} minutes',
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      if (notes.isNotEmpty) ...[
        const SizedBox(height: 12),
        const SectionHeader('Smart Notifications'),
        const SizedBox(height: 8),
        ...notes,
      ],
      AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('How we calculate your time'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final t in const [
                  'Your current location',
                  'Clinic location',
                  "Doctor's recent pace",
                  'Time of day traffic',
                  'Your queue number',
                ])
                  Chip(label: Text(t, style: const TextStyle(fontSize: 12))),
              ],
            ),
          ],
        ),
      ),
    ];
  }

  Widget _kv(String k, String v) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(k, style: const TextStyle(fontSize: 12, color: AppColors.textLight)),
      Text(
        v,
        style: const TextStyle(
          fontWeight: FontWeight.bold,
          color: AppColors.darkTeal,
        ),
      ),
    ],
  );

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
