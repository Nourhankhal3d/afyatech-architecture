import 'package:flutter/material.dart';

import 'package:afyatech_architecture/app/widgets.dart';

/// FR-056: a receptionist books for a patient. The service exists
/// (`BookingService.createReceptionBooking`), but the screen cannot be built yet: staff cannot
/// read `users` (Security Rules), so there is no way to find or identify the patient. A decision
/// on how staff look a patient up (and the rule or function for it) is needed first.
/// Not linked from the reception home for that reason.
class ReceptionBookingScreen extends StatelessWidget {
  const ReceptionBookingScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Book for a patient')),
    body: const StateView.empty(
      'Booking for a patient is not available yet: patient lookup is not defined.',
    ),
  );
}
