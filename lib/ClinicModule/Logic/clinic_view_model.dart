import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:afyatech_architecture/ClinicModule/Data/slot_repository.dart';

class ClinicViewModel extends ChangeNotifier {
  ClinicViewModel(this._slots);

  final SlotRepository _slots;

  List<Map<String, dynamic>> freeSlots = const [];
  StreamSubscription<List<Map<String, dynamic>>>? _sub;

  void watchSlots(String doctorId, String branchId, DateTime from) {
    _sub?.cancel();
    _sub = _slots.watchFree(doctorId, branchId, from).listen((slots) {
      freeSlots = slots;
      notifyListeners();
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
