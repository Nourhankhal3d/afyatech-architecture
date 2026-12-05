import 'package:flutter/material.dart';

import 'package:afyatech_architecture/BookingModule/Data/booking_model.dart';
import 'package:afyatech_architecture/BookingModule/Logic/branch_bookings_view_model.dart';
import 'package:afyatech_architecture/PaymentModule/Logic/payment_service.dart';
import 'package:afyatech_architecture/app/app_dependencies.dart';
import 'package:afyatech_architecture/app/doctor_name.dart';
import 'package:afyatech_architecture/app/session.dart';
import 'package:afyatech_architecture/app/widgets.dart';

/// Confirmed bookings of one branch for the receptionist (FR-040, FR-042, FR-078): record the
/// clinic payment, then check the patient in. Patient lookup and booking for a patient are not
/// here (see reception_booking_screen.dart).
class BranchBookingsScreen extends StatefulWidget {
  const BranchBookingsScreen({
    super.key,
    required this.session,
    required this.branchId,
  });

  final Session session;
  final String branchId;

  @override
  State<BranchBookingsScreen> createState() => _BranchBookingsScreenState();
}

class _BranchBookingsScreenState extends State<BranchBookingsScreen> {
  BranchBookingsViewModel? _vm;
  Stream<List<Booking>>? _stream;
  int _refresh = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final d = AppScope.of(context);
    _vm ??= BranchBookingsViewModel(d.paymentService, d.checkIn);
    _stream ??= d.bookings.watchForBranch(widget.branchId);
  }

  @override
  void dispose() {
    _vm?.dispose();
    super.dispose();
  }

  String _message(String key) =>
      key == 'payment_required' ? 'Record the payment first.' : errorText(key);

  Future<void> _act(Future<void> Function() action) async {
    await action();
    if (!mounted) return;
    setState(() => _refresh++);
    showSnack(
      context,
      _vm!.error == null ? (_vm!.info ?? 'Done.') : _message(_vm!.error!),
    );
  }

  @override
  Widget build(BuildContext context) {
    final deps = AppScope.of(context);
    final now = DateTime.now();
    final dayStart = DateTime(now.year, now.month, now.day);
    return Scaffold(
      appBar: AppBar(title: const Text('Today\'s bookings')),
      body: ListenableBuilder(
        listenable: _vm!,
        builder: (context, _) => Column(
          children: [
            if (_vm!.busy) const LinearProgressIndicator(),
            Expanded(
              child: StreamList<Booking>(
                stream: _stream!,
                emptyText: 'No confirmed bookings today.',
                transform: (all) => [
                  for (final b in all)
                    if (b.status == BookingStatus.confirmed &&
                        !b.slotStart.isBefore(dayStart) &&
                        b.slotStart.isBefore(
                          dayStart.add(const Duration(days: 1)),
                        ))
                      b,
                ]..sort((a, b) => a.slotStart.compareTo(b.slotStart)),
                itemBuilder: (context, b) => AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      DoctorName(b.doctorId),
                      Text(formatDateTime(b.slotStart)),
                      FutureBuilder<PaymentStatus?>(
                        key: ValueKey('${b.id}-$_refresh'),
                        future: deps.paymentService.statusOf(b.id),
                        builder: (context, snap) {
                          if (snap.connectionState != ConnectionState.done)
                            return const LinearProgressIndicator();
                          final paid = snap.data == PaymentStatus.paid;
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                paid ? 'Fee recorded' : 'Fee not recorded yet',
                              ),
                              Wrap(
                                spacing: 8,
                                children: [
                                  if (!paid)
                                    TextButton(
                                      onPressed: _vm!.busy
                                          ? null
                                          : () => _act(
                                              () => _vm!.recordPayment(b),
                                            ),
                                      child: const Text('Record payment'),
                                    ),
                                  if (paid)
                                    TextButton(
                                      onPressed: _vm!.busy
                                          ? null
                                          : () => _act(() => _vm!.checkIn(b)),
                                      child: const Text('Check in'),
                                    ),
                                ],
                              ),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
