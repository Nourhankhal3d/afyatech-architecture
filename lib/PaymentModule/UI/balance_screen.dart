import 'package:flutter/material.dart';

import 'package:afyatech_architecture/PaymentModule/Logic/balance_view_model.dart';
import 'package:afyatech_architecture/app/app_colors.dart';
import 'package:afyatech_architecture/app/app_dependencies.dart';
import 'package:afyatech_architecture/app/session.dart';
import 'package:afyatech_architecture/app/widgets.dart';

/// FR-052: the patient's account balance, kept by the server. Refund requests are made from
/// "My bookings" (a refund belongs to one paid booking). A transaction list is not offered: no
/// transactions collection exists in the data model.
class BalanceScreen extends StatefulWidget {
  const BalanceScreen({super.key, required this.session});

  final Session session;

  @override
  State<BalanceScreen> createState() => _BalanceScreenState();
}

class _BalanceScreenState extends State<BalanceScreen> {
  BalanceViewModel? _vm;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _vm ??= BalanceViewModel(AppScope.of(context).balances)
      ..listen(widget.session.uid);
  }

  @override
  void dispose() {
    _vm?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Balance')),
    body: ListenableBuilder(
      listenable: _vm!,
      builder: (context, _) {
        if (_vm!.error != null)
          return StateView.error('Could not load your balance.');
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            AppCard(
              color: AppColors.pastelGreen,
              child: Column(
                children: [
                  const Text('Account balance'),
                  Text(
                    formatMoney(_vm!.balancePiasters),
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      color: AppColors.darkTeal,
                    ),
                  ),
                ],
              ),
            ),
            const AppCard(
              child: Text(
                'Your balance is credited when you cancel an online-paid booking in time, and can pay a new booking. For a refund to the original payment method, open My bookings and choose Request refund.',
              ),
            ),
          ],
        );
      },
    ),
  );
}
