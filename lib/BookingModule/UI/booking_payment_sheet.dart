import 'package:flutter/material.dart';

import 'package:afyatech_architecture/BookingModule/Data/booking_model.dart';
import 'package:afyatech_architecture/BookingModule/Logic/booking_view_model.dart';
import 'package:afyatech_architecture/BookingModule/UI/appointment_confirmed_view.dart';
import 'package:afyatech_architecture/PaymentModule/Logic/payment_service.dart';
import 'package:afyatech_architecture/PaymentModule/Logic/payment_view_model.dart';
import 'package:afyatech_architecture/app/app_dependencies.dart';
import 'package:afyatech_architecture/app/widgets.dart';

/// FR-038, FR-039, FR-041, FR-053: choose how to pay for a held booking. Every choice is a
/// request to the server; this screen shows what the server returned and the booking/payment
/// status it reads back. Nothing is confirmed locally.
class BookingPaymentSheet extends StatefulWidget {
  const BookingPaymentSheet({
    super.key,
    required this.booking,
    required this.doctorId,
  });

  final Booking booking;
  final String doctorId;

  @override
  State<BookingPaymentSheet> createState() => _BookingPaymentSheetState();
}

class _BookingPaymentSheetState extends State<BookingPaymentSheet> {
  PaymentViewModel? _pay;
  BookingViewModel? _book;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final d = AppScope.of(context);
    _pay ??= PaymentViewModel(d.paymentService);
    _book ??= BookingViewModel(d.bookingService);
  }

  @override
  void dispose() {
    _pay?.dispose();
    _book?.dispose();
    super.dispose();
  }

  Future<void> _run(
    Future<void> Function() action,
    String Function() error,
    String okText,
  ) async {
    await action();
    if (!mounted) return;
    final e = error();
    showSnack(context, e.isEmpty ? okText : errorText(e));
  }

  @override
  Widget build(BuildContext context) {
    final id = widget.booking.id;
    return Scaffold(
      appBar: AppBar(title: const Text('Payment')),
      body: StreamBuilder<Booking?>(
        stream: AppScope.of(context).bookings.watchOne(id),
        builder: (context, snap) {
          final status = snap.data?.status;
          return ListenableBuilder(
            listenable: Listenable.merge([_pay!, _book!]),
            builder: (context, _) {
              final busy = _pay!.busy || _book!.busy;
              if (status == BookingStatus.confirmed) {
                return AppointmentConfirmedView(
                  booking: snap.data!,
                  doctorId: widget.doctorId,
                );
              }
              if (status == BookingStatus.expired ||
                  status == BookingStatus.cancelled) {
                return const StateView.error(
                  'This booking is no longer active. Book again.',
                );
              }
              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  const AppCard(
                    child: Text(
                      'Your slot is held for 5 minutes. Choose how to pay.',
                    ),
                  ),
                  if (busy) const LinearProgressIndicator(),
                  FilledButton(
                    onPressed: busy
                        ? null
                        : () => _run(
                            () => _pay!.pay(id),
                            () => _pay!.error ?? '',
                            'Checkout started.',
                          ),
                    child: const Text('Pay online'),
                  ),
                  if (_pay!.checkoutUrl != null)
                    AppCard(
                      child: SelectableText(
                        'Complete the payment here: ${_pay!.checkoutUrl}',
                      ),
                    ),
                  const SizedBox(height: 8),
                  FilledButton(
                    onPressed: busy
                        ? null
                        : () => _run(
                            () => _pay!.payWithBalance(id),
                            () => _pay!.error ?? '',
                            'Paid from your balance.',
                          ),
                    child: const Text('Pay with account balance'),
                  ),
                  if (_pay!.balancePiasters != null &&
                      _pay!.status == PaymentStatus.paid)
                    AppCard(
                      child: Text(
                        'Balance now: ${formatMoney(_pay!.balancePiasters!)}',
                      ),
                    ),
                  const SizedBox(height: 8),
                  FilledButton(
                    onPressed: busy
                        ? null
                        : () => _run(
                            () => _book!.payAtClinic(id),
                            () => _book!.error ?? '',
                            'Booking confirmed. Pay at the clinic.',
                          ),
                    child: const Text('Pay at the clinic'),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}
