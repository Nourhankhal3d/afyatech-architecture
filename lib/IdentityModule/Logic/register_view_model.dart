import 'package:flutter/foundation.dart';

import 'package:afyatech_architecture/IdentityModule/Data/user_repository.dart';
import 'package:afyatech_architecture/IdentityModule/External/firebase_auth_client.dart';
import 'package:afyatech_architecture/IdentityModule/Logic/verification_service.dart';

/// FR-001 to FR-007: self-registration. Only `patient` and `doctor` accounts can be created here;
/// the Security Rules refuse any other role, and a doctor always starts as pending.
class RegisterViewModel extends ChangeNotifier {
  RegisterViewModel(this._auth, this._users, this._verification);

  final FirebaseAuthClient _auth;
  final UserRepository _users;
  final VerificationService _verification;

  bool busy = false;
  String? error;
  bool done = false;

  Future<void> register({
    required String email,
    required String password,
    required String name,
    required bool asDoctor,
    String? specialty,
    String? phone,
    String? bloodType,
    int? age,
  }) async {
    busy = true;
    error = null;
    notifyListeners();
    try {
      final uid = await _auth.register(email, password);
      await _users.save(uid, {
        'role': asDoctor ? 'doctor' : 'patient',
        'name': name,
        'email': email,
        if (phone != null && phone.isNotEmpty) 'phone': phone,
        if (bloodType != null) 'bloodType': bloodType,
        if (age != null) 'age': age,
      });
      if (asDoctor) {
        await _verification.register(uid, {
          'name': name,
          if (specialty != null) 'specialty': specialty,
        });
      }
      done = true;
    } catch (e) {
      error = e.toString();
    } finally {
      busy = false;
      notifyListeners();
    }
  }
}
