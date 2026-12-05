import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:afyatech_architecture/PaymentModule/Data/balance_repository.dart';

/// FR-052: shows the balance the server maintains. Never changes it.
class BalanceViewModel extends ChangeNotifier {
  BalanceViewModel(this._repo);

  final BalanceRepository _repo;

  int balancePiasters = 0;
  String? error;
  StreamSubscription<int>? _sub;

  void listen(String patientId) {
    _sub?.cancel();
    _sub = _repo
        .watch(patientId)
        .listen(
          (v) {
            balancePiasters = v;
            error = null;
            notifyListeners();
          },
          onError: (Object e) {
            error = 'balance_unavailable';
            notifyListeners();
          },
        );
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
