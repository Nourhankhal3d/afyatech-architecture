import 'package:flutter/foundation.dart';

import 'package:afyatech_architecture/IdentityModule/External/firebase_auth_client.dart';

class AuthViewModel extends ChangeNotifier {
  AuthViewModel(this._auth);

  final FirebaseAuthClient _auth;

  bool busy = false;
  String? error;
  String? uid;

  Future<void> signIn(String email, String password) => _run(() async {
        uid = await _auth.signIn(email, password);
      });

  Future<void> sendPasswordReset(String email) => _run(() => _auth.sendPasswordReset(email));

  Future<void> _run(Future<void> Function() action) async {
    busy = true;
    error = null;
    notifyListeners();
    try {
      await action();
    } catch (e) {
      error = e.toString();
    } finally {
      busy = false;
      notifyListeners();
    }
  }
}
