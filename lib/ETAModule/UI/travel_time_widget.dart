import 'package:flutter/material.dart';

import 'package:afyatech_architecture/ETAModule/Logic/eta_service.dart';

/// FR-063 and FR-064: travel duration and expected arrival time.
class TravelTimeWidget extends StatelessWidget {
  const TravelTimeWidget({super.key, required this.estimate});

  final TravelEstimate estimate;

  @override
  Widget build(BuildContext context) {
    final arrival = TimeOfDay.fromDateTime(
      estimate.expectedArrival,
    ).format(context);
    final approx = estimate.approximate ? ' (approximate)' : '';
    return ListTile(
      leading: const Icon(Icons.directions_car),
      title: Text('Travel time: ${estimate.travelTime.inMinutes} min$approx'),
      subtitle: Text('Expected arrival: $arrival'),
    );
  }
}
