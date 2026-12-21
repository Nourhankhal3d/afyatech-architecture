import 'package:flutter/material.dart';

import 'package:afyatech_architecture/BookingModule/Data/booking_model.dart';
import 'package:afyatech_architecture/app/app_colors.dart';
import 'package:afyatech_architecture/app/app_dependencies.dart';
import 'package:afyatech_architecture/app/kit.dart';
import 'package:afyatech_architecture/app/widgets.dart';

/// Appointment Confirmed (Phase 3, Flow 3), shown once the server reports the booking as
/// confirmed. The "+50 points" line is the backend's reward for a confirmed booking
/// (`rewards.ts`); it is not added here.
class AppointmentConfirmedView extends StatelessWidget {
  const AppointmentConfirmedView({
    super.key,
    required this.booking,
    required this.doctorId,
  });

  final Booking booking;
  final String doctorId;

  static String _two(int n) => n.toString().padLeft(2, '0');

  @override
  Widget build(BuildContext context) {
    final t = booking.slotStart;
    final date = '${_two(t.day)}/${_two(t.month)}/${t.year}';
    final time = '${_two(t.hour)}:${_two(t.minute)}';
    return FutureBuilder<Map<String, dynamic>?>(
      future: AppScope.of(context).doctors.get(doctorId),
      builder: (context, snap) {
        final d = snap.data;
        final fee = d?['consultationFeePiasters'];
        Widget row(String k, String v) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              Text(k, style: const TextStyle(color: AppColors.textLight)),
              const Spacer(),
              Text(v, style: const TextStyle(fontWeight: FontWeight.w600)),
            ],
          ),
        );
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Icon(
              Icons.check_circle,
              size: 80,
              color: AppColors.navigationTeal,
            ),
            const SizedBox(height: 8),
            const Text(
              'Appointment Confirmed',
              textAlign: TextAlign.center,
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 22),
            ),
            const SizedBox(height: 16),
            AppCard(
              child: Column(
                children: [
                  row('Doctor', (d?['name'] as String?) ?? 'Doctor'),
                  if (d?['specialty'] is String)
                    row('Specialty', d!['specialty'] as String),
                  row('Type', 'In-Clinic Visit'),
                  row('Date', date),
                  row('Time', time),
                  if (fee is int) row('Fee', formatMoney(fee)),
                ],
              ),
            ),
            const SizedBox(height: 12),
            const Center(
              child: Text(
                'Please arrive 10 minutes early',
                style: TextStyle(color: AppColors.textLight),
              ),
            ),
            const SizedBox(height: 12),
            TealCard(
              color: AppColors.burntOrange,
              child: const Row(
                children: [
                  Icon(Icons.star, color: Colors.white),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'You Earned Points!',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Text(
                    '+50',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 22,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            OrangeButton(
              label: 'Done',
              onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
            ),
          ],
        );
      },
    );
  }
}
