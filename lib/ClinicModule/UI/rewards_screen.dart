import 'package:flutter/material.dart';

import 'package:afyatech_architecture/app/app_colors.dart';
import 'package:afyatech_architecture/app/kit.dart';
import 'package:afyatech_architecture/app/widgets.dart';

/// Rewards & Offers (Phase 3, Flow 8). Points are the patient's `rewardPoints`, 50 for each
/// confirmed booking, added by the backend. The offer list is the catalogue from the design;
/// redeeming needs a backend that spends points and does not exist yet, so Redeem says so.
class RewardsScreen extends StatelessWidget {
  const RewardsScreen({super.key, required this.points});

  final int points;

  static const offers = [
    ('Free Consultation', 800, Icons.medical_services_outlined),
    ('Lab Tests Discount', 500, Icons.science_outlined),
    ('X-Ray Discount', 600, Icons.image_outlined),
    ('Medication Voucher', 400, Icons.medication_outlined),
    ('Health Checkup', 900, Icons.monitor_heart_outlined),
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Rewards & Offers')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        TealCard(
          color: AppColors.navigationTeal,
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Your Points',
                      style: TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                    Text(
                      '$points',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 32,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                '${offers.length} offers',
                style: const TextStyle(color: Colors.white),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        for (final (title, cost, icon) in offers)
          AppCard(
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: AppColors.pastelBlue,
                  child: Icon(icon, color: AppColors.navigationTeal),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Text(
                        '$cost points',
                        style: const TextStyle(
                          color: AppColors.textLight,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                FilledButton(
                  onPressed: points >= cost
                      ? () => showSnack(
                          context,
                          'Redeeming is not available yet.',
                        )
                      : null,
                  child: const Text('Redeem'),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}
