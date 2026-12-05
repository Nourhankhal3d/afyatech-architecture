import 'package:flutter/material.dart';

import 'package:afyatech_architecture/SubscriptionModule/Logic/subscription_service.dart';
import 'package:afyatech_architecture/SubscriptionModule/Logic/subscription_view_model.dart';
import 'package:afyatech_architecture/app/app_dependencies.dart';
import 'package:afyatech_architecture/app/session.dart';
import 'package:afyatech_architecture/app/widgets.dart';

/// FR-122: the doctor's subscription status as recorded by the server. Paying the monthly fee
/// (FR-121) is not offered: the fee, the payment flow and a gateway are undecided
/// (functions/README.md, "Requirements checked against asr.txt").
class SubscriptionScreen extends StatefulWidget {
  const SubscriptionScreen({super.key, required this.session});

  final Session session;

  @override
  State<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends State<SubscriptionScreen> {
  SubscriptionViewModel? _vm;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_vm == null) {
      final d = AppScope.of(context);
      _vm = SubscriptionViewModel(d.subscriptionService, d.invoices)
        ..load(widget.session.uid);
    }
  }

  @override
  void dispose() {
    _vm?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Subscription')),
    body: ListenableBuilder(
      listenable: _vm!,
      builder: (context, _) {
        final vm = _vm!;
        if (vm.busy) return const StateView.loading();
        if (vm.error != null)
          return StateView.error('Could not load the subscription.');
        final text = switch (vm.status) {
          null => 'No subscription has been created for your account yet.',
          SubscriptionStatus.freePeriod =>
            'Free period: your first three months are free.',
          SubscriptionStatus.active => 'Active: your subscription is paid.',
          SubscriptionStatus.suspended =>
            'Suspended: the free period ended and no payment is recorded.',
        };
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            AppCard(
              child: Text(
                text,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            const AppCard(
              child: Text(
                'Online payment of the monthly fee is not available yet.',
              ),
            ),
          ],
        );
      },
    ),
  );
}
