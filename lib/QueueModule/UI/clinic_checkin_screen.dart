import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'package:afyatech_architecture/BookingModule/Data/booking_model.dart';
import 'package:afyatech_architecture/app/app_colors.dart';
import 'package:afyatech_architecture/app/kit.dart';

/// What the QR code holds. The receptionist scanner is not built: reception checks patients in
/// by hand from the branch bookings list, so this code is also readable as plain text below it.
String checkInPayload(String bookingId) => 'afya:booking:$bookingId';

/// Clinic Check-In: the patient shows this code at reception.
class ClinicCheckInScreen extends StatelessWidget {
  const ClinicCheckInScreen({
    super.key,
    required this.booking,
    required this.checkedIn,
  });

  final Booking booking;
  final bool checkedIn;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Clinic Check-In')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        if (checkedIn)
          const Center(
            child: Column(
              children: [
                Icon(
                  Icons.check_circle,
                  size: 64,
                  color: AppColors.primaryCyan,
                ),
                SizedBox(height: 8),
                Text(
                  'Check-In Successful',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                ),
              ],
            ),
          )
        else ...[
          Center(
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
              ),
              child: QrImageView(data: checkInPayload(booking.id), size: 220),
            ),
          ),
          const SizedBox(height: 12),
          const Center(
            child: Text(
              'Show this code at reception',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
        const SizedBox(height: 24),
        const SectionHeader('Your Medical File Includes'),
        const SizedBox(height: 8),
        for (final t in const [
          'Prescriptions',
          'Medical history',
          'Your booking details',
        ])
          ListTile(
            dense: true,
            leading: const Icon(Icons.check, color: AppColors.darkTeal),
            title: Text(t),
          ),
        const SizedBox(height: 16),
        const SectionHeader('Next Step'),
        const SizedBox(height: 8),
        Text(
          checkedIn
              ? 'Wait for your turn. Your position updates live on the queue screen.'
              : 'Reception will confirm your booking and add you to the queue.',
          style: const TextStyle(color: AppColors.textLight),
        ),
      ],
    ),
  );
}
