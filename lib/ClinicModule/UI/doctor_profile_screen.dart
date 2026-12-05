import 'package:flutter/material.dart';

import 'package:afyatech_architecture/BookingModule/Logic/booking_view_model.dart';
import 'package:afyatech_architecture/BookingModule/UI/booking_payment_sheet.dart';
import 'package:afyatech_architecture/BookingModule/UI/intake_form_widget.dart';
import 'package:afyatech_architecture/app/app_dependencies.dart';
import 'package:afyatech_architecture/app/session.dart';
import 'package:afyatech_architecture/app/widgets.dart';

/// FR-031 to FR-036: doctor details, free slots, intake form, then the hold. The slot is held
/// for 5 minutes; the next step is choosing how to pay (booking_payment_sheet.dart).
class DoctorProfileScreen extends StatefulWidget {
  const DoctorProfileScreen({
    super.key,
    required this.session,
    required this.doctorId,
  });

  final Session session;
  final String doctorId;

  @override
  State<DoctorProfileScreen> createState() => _DoctorProfileScreenState();
}

class _DoctorProfileScreenState extends State<DoctorProfileScreen> {
  BookingViewModel? _vm;
  Stream<List<Map<String, dynamic>>>? _slots;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final d = AppScope.of(context);
    _vm ??= BookingViewModel(d.bookingService);
    _slots ??= d.slots.watchFreeForDoctor(widget.doctorId, DateTime.now());
  }

  @override
  void dispose() {
    _vm?.dispose();
    super.dispose();
  }

  Future<void> _book(Map<String, dynamic> slot) async {
    final intake = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      builder: (_) => Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          16,
          16,
          MediaQuery.of(context).viewInsets.bottom + 16,
        ),
        child: IntakeFormWidget(onSubmit: (a) => Navigator.of(context).pop(a)),
      ),
    );
    if (intake == null || !mounted) return;
    await _vm!.book(
      patientId: widget.session.uid,
      doctorId: widget.doctorId,
      branchId: slot['branchId'] as String,
      slotId: slot['id'] as String,
      slotStart: toDate(slot['start'])!,
      intake: intake,
    );
    if (!mounted) return;
    if (_vm!.error != null) {
      showSnack(context, errorText(_vm!.error!));
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BookingPaymentSheet(
          booking: _vm!.current!,
          doctorId: widget.doctorId,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final deps = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Doctor')),
      body: ListenableBuilder(
        listenable: _vm!,
        builder: (context, _) => Column(
          children: [
            FutureBuilder<Map<String, dynamic>?>(
              future: deps.doctors.get(widget.doctorId),
              builder: (context, snap) {
                final d = snap.data;
                return Padding(
                  padding: const EdgeInsets.all(16),
                  child: AppCard(
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                (d?['name'] as String?) ?? 'Doctor',
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text((d?['specialty'] as String?) ?? ''),
                            ],
                          ),
                        ),
                        if (d?['consultationFeePiasters'] is int)
                          Text(
                            formatMoney(d!['consultationFeePiasters'] as int),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
            if (_vm!.busy) const LinearProgressIndicator(),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Available slots',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ),
            Expanded(
              child: StreamList<Map<String, dynamic>>(
                stream: _slots!,
                emptyText: 'No free slots right now.',
                itemBuilder: (context, s) => AppCard(
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(formatDateTime(toDate(s['start'])!)),
                      ),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(100, 40),
                        ),
                        onPressed: _vm!.busy ? null : () => _book(s),
                        child: const Text('Book'),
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
