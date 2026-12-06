import 'package:flutter/material.dart';

import 'package:afyatech_architecture/BookingModule/Data/booking_model.dart';
import 'package:afyatech_architecture/BookingModule/Logic/booking_view_model.dart';
import 'package:afyatech_architecture/BookingModule/UI/booking_payment_sheet.dart';
import 'package:afyatech_architecture/PaymentModule/Logic/refund_view_model.dart';
import 'package:afyatech_architecture/QueueModule/UI/queue_status_screen.dart';
import 'package:afyatech_architecture/app/app_colors.dart';
import 'package:afyatech_architecture/app/kit.dart';
import 'package:afyatech_architecture/app/app_dependencies.dart';
import 'package:afyatech_architecture/app/doctor_name.dart';
import 'package:afyatech_architecture/app/session.dart';
import 'package:afyatech_architecture/app/widgets.dart';

/// Upcoming bookings and history (FR-046 to FR-049), with cancel, pay, check-in and refund request.
class MyBookingsScreen extends StatefulWidget {
  const MyBookingsScreen({super.key, required this.session});

  final Session session;

  @override
  State<MyBookingsScreen> createState() => _MyBookingsScreenState();
}

class _MyBookingsScreenState extends State<MyBookingsScreen> {
  BookingViewModel? _vm;
  RefundViewModel? _refunds;
  Stream<List<Booking>>? _stream;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final d = AppScope.of(context);
    _vm ??= BookingViewModel(d.bookingService);
    _refunds ??= RefundViewModel(d.refundService);
  }

  @override
  void dispose() {
    _vm?.dispose();
    _refunds?.dispose();
    super.dispose();
  }

  Future<void> _cancel(Booking b) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Cancel this booking?'),
        content: const Text(
          'An eligible online fee is credited to your balance by the system.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Keep'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Cancel booking'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _vm!.cancel(b.id);
    if (mounted)
      showSnack(
        context,
        _vm!.error == null ? 'Booking cancelled.' : errorText(_vm!.error!),
      );
  }

  Future<void> _requestRefund(Booking b) async {
    final payment = await AppScope.of(context).payments.get(b.id);
    if (!mounted) return;
    final amount = payment?['amountPiasters'];
    if (payment?['status'] != 'paid' ||
        payment?['method'] != 'online' ||
        amount is! int) {
      showSnack(
        context,
        'Only a paid online fee can be refunded to the original method.',
      );
      return;
    }
    await _refunds!.request(
      paymentId: b.id,
      patientId: widget.session.uid,
      amountPiasters: amount,
    );
    if (mounted)
      showSnack(
        context,
        _refunds!.error == null
            ? 'Refund requested.'
            : errorText(_refunds!.error!),
      );
  }

  static String _statusLabel(BookingStatus s) => switch (s) {
    BookingStatus.paymentPending => 'Awaiting payment',
    BookingStatus.confirmed => 'Confirmed',
    BookingStatus.expired => 'Expired',
    BookingStatus.cancelled => 'Cancelled',
  };

  @override
  Widget build(BuildContext context) {
    final deps = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('My bookings')),
      body: StreamList<Booking>(
        stream: _stream ??= deps.bookings.watchForPatient(widget.session.uid),
        transform: (l) =>
            [...l]..sort((a, b) => b.slotStart.compareTo(a.slotStart)),
        emptyText: 'You have no bookings yet.',
        itemBuilder: (context, b) {
          final active =
              b.status == BookingStatus.paymentPending ||
              b.status == BookingStatus.confirmed;
          return AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DoctorName(b.doctorId),
                Text(formatDateTime(b.slotStart)),
                const SizedBox(height: 6),
                StatusChip(
                  _statusLabel(b.status),
                  color: b.status == BookingStatus.confirmed
                      ? AppColors.pastelGreen
                      : b.status == BookingStatus.paymentPending
                      ? const Color(0xFFFFE9D6)
                      : AppColors.pastelPink,
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    if (b.status == BookingStatus.paymentPending)
                      TextButton(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => BookingPaymentSheet(
                              booking: b,
                              doctorId: b.doctorId,
                            ),
                          ),
                        ),
                        child: const Text('Pay'),
                      ),
                    if (b.status == BookingStatus.confirmed)
                      TextButton(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => QueueStatusScreen(
                              session: widget.session,
                              booking: b,
                            ),
                          ),
                        ),
                        child: const Text('Check in / queue'),
                      ),
                    if (active)
                      TextButton(
                        onPressed: () => _cancel(b),
                        child: const Text('Cancel'),
                      ),
                    if (b.status == BookingStatus.confirmed ||
                        b.status == BookingStatus.cancelled)
                      TextButton(
                        onPressed: () => _requestRefund(b),
                        child: const Text('Request refund'),
                      ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
