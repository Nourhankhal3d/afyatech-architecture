import 'package:flutter/material.dart';

import 'package:afyatech_architecture/BookingModule/Logic/booking_view_model.dart';
import 'package:afyatech_architecture/BookingModule/UI/booking_payment_sheet.dart';
import 'package:afyatech_architecture/BookingModule/UI/intake_form_widget.dart';
import 'package:afyatech_architecture/app/app_colors.dart';
import 'package:afyatech_architecture/app/app_dependencies.dart';
import 'package:afyatech_architecture/app/kit.dart';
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
  DateTime? _day;
  Map<String, dynamic>? _picked;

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

  static const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  static const _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec', //
  ];

  String _time(DateTime d) {
    final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    return '$h:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'AM' : 'PM'}';
  }

  @override
  Widget build(BuildContext context) {
    final deps = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Book Appointment')),
      body: ListenableBuilder(
        listenable: _vm!,
        builder: (context, _) => FutureBuilder<Map<String, dynamic>?>(
          future: deps.doctors.get(widget.doctorId),
          builder: (context, doc) {
            final d = doc.data;
            final name = (d?['name'] as String?) ?? 'Doctor';
            final fee = d?['consultationFeePiasters'] is int
                ? formatMoney(d!['consultationFeePiasters'] as int)
                : null;
            return StreamBuilder<List<Map<String, dynamic>>>(
              stream: _slots!,
              builder: (context, snap) {
                if (snap.hasError)
                  return StateView.error(errorText(snap.error!));
                final slots = snap.data ?? const <Map<String, dynamic>>[];
                DateTime start(Map<String, dynamic> s) => toDate(s['start'])!;
                DateTime dayOf(DateTime t) => DateTime(t.year, t.month, t.day);
                final days = {for (final s in slots) dayOf(start(s))}.toList()
                  ..sort();
                final day = _day != null && days.contains(_day)
                    ? _day
                    : (days.isEmpty ? null : days.first);
                final times = [
                  for (final s in slots)
                    if (day != null && dayOf(start(s)) == day) s,
                ]..sort((a, b) => start(a).compareTo(start(b)));
                final picked =
                    _picked != null &&
                        times.any((t) => t['id'] == _picked!['id'])
                    ? _picked
                    : null;
                return ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.pastelBlue,
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Row(
                        children: [
                          DoctorAvatar(
                            name: name,
                            photoUrl: d?['photoUrl'] as String?,
                            size: 76,
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  name,
                                  style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.navigationTeal,
                                  ),
                                ),
                                Text(
                                  (d?['specialty'] as String?) ?? '',
                                  style: const TextStyle(
                                    color: AppColors.navigationTeal,
                                  ),
                                ),
                                if (fee != null) ...[
                                  const SizedBox(height: 10),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.darkTeal,
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    child: Text(
                                      'Consultation: $fee',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_vm!.busy) const LinearProgressIndicator(),
                    const SizedBox(height: 20),
                    const SectionHeader('Select Appointment Type'),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _typeCard(
                            Icons.apartment,
                            'In-Clinic Visit',
                            selected: true,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _typeCard(
                            Icons.videocam_outlined,
                            'Online Consultation',
                            selected: false,
                            note: 'Coming soon',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    if (snap.connectionState == ConnectionState.waiting &&
                        !snap.hasData)
                      const Padding(
                        padding: EdgeInsets.all(24),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (days.isEmpty)
                      const StateView.empty('No free slots right now.')
                    else ...[
                      const SectionHeader('Select Date'),
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 84,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          children: [
                            for (final x in days)
                              GestureDetector(
                                onTap: () => setState(() {
                                  _day = x;
                                  _picked = null;
                                }),
                                child: Container(
                                  width: 64,
                                  margin: const EdgeInsets.only(right: 10),
                                  decoration: BoxDecoration(
                                    color: x == day
                                        ? AppColors.burntOrange
                                        : Colors.white,
                                    borderRadius: BorderRadius.circular(16),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withValues(
                                          alpha: 0.06,
                                        ),
                                        blurRadius: 8,
                                      ),
                                    ],
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        _weekdays[x.weekday - 1],
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: x == day
                                              ? Colors.white
                                              : AppColors.textLight,
                                        ),
                                      ),
                                      Text(
                                        '${x.day}',
                                        style: TextStyle(
                                          fontSize: 20,
                                          fontWeight: FontWeight.bold,
                                          color: x == day
                                              ? Colors.white
                                              : AppColors.navigationTeal,
                                        ),
                                      ),
                                      Text(
                                        _months[x.month - 1],
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: x == day
                                              ? Colors.white
                                              : AppColors.textLight,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      const SectionHeader('Available Time'),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          for (final t in times)
                            GestureDetector(
                              onTap: () => setState(() => _picked = t),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: picked?['id'] == t['id']
                                      ? AppColors.primaryCyan
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(30),
                                  border: Border.all(
                                    color: AppColors.darkTeal,
                                    width: 1.5,
                                  ),
                                ),
                                child: Text(
                                  _time(start(t)),
                                  style: TextStyle(
                                    color: picked?['id'] == t['id']
                                        ? Colors.white
                                        : AppColors.darkTeal,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      if (picked != null) ...[
                        const SizedBox(height: 20),
                        const SectionHeader('Booking Summary'),
                        AppCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _summary(Icons.person_outline, name),
                              _summary(Icons.apartment, 'In-Clinic Visit'),
                              _summary(
                                Icons.calendar_today_outlined,
                                '${_weekdays[start(picked).weekday - 1]}, '
                                '${_months[start(picked).month - 1]} ${start(picked).day}, ${start(picked).year}',
                              ),
                              _summary(Icons.access_time, _time(start(picked))),
                              if (fee != null)
                                _summary(
                                  Icons.attach_money,
                                  'Consultation Fee: $fee',
                                ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      OrangeButton(
                        label: 'Proceed to Confirmation',
                        onPressed: picked == null || _vm!.busy
                            ? null
                            : () => _book(picked),
                      ),
                    ],
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }

  Widget _typeCard(IconData icon, String label, {required bool selected, String? note}) =>
      Opacity(
        opacity: selected ? 1 : 0.5,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 18),
          decoration: BoxDecoration(
            color: selected ? AppColors.primaryCyan : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.primaryCyan, width: 1.5),
          ),
          child: Column(
            children: [
              Icon(icon, color: selected ? Colors.white : AppColors.darkTeal),
              const SizedBox(height: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  color: selected ? Colors.white : AppColors.darkTeal,
                ),
              ),
              if (note != null)
                Text(note, style: const TextStyle(fontSize: 10, color: AppColors.textLight)),
            ],
          ),
        ),
      );

  Widget _summary(IconData icon, String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      children: [
        Icon(icon, size: 18, color: AppColors.darkTeal),
        const SizedBox(width: 12),
        Expanded(child: Text(text, style: const TextStyle(fontSize: 13))),
      ],
    ),
  );
}
