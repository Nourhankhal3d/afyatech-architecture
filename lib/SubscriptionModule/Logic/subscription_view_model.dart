import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:afyatech_architecture/SubscriptionModule/Data/invoice_repository.dart';
import 'package:afyatech_architecture/SubscriptionModule/Logic/subscription_service.dart';

/// FR-122 (status) and FR-123 (invoices): read-only views of what the server wrote.
class SubscriptionViewModel extends ChangeNotifier {
  SubscriptionViewModel(
    this._service,
    this._invoices, {
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final SubscriptionService _service;
  final InvoiceRepository _invoices;
  final DateTime Function() _now;

  SubscriptionStatus? status;
  List<Map<String, dynamic>> invoices = const [];
  String? error;
  bool busy = false;
  StreamSubscription<List<Map<String, dynamic>>>? _sub;

  Future<void> load(String doctorId) async {
    busy = true;
    error = null;
    notifyListeners();
    try {
      status = await _service.statusOf(doctorId, _now());
    } catch (_) {
      error = 'subscription_unavailable';
    } finally {
      busy = false;
      notifyListeners();
    }
    await _sub?.cancel();
    _sub = _invoices
        .watchFor(doctorId)
        .listen(
          (i) {
            invoices = i;
            notifyListeners();
          },
          onError: (Object e) {
            error = 'invoices_unavailable';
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
