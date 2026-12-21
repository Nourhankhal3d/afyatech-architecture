import 'package:firebase_auth/firebase_auth.dart';

/// Thin wrapper over Firebase Authentication (External layer, IdentityModule).
class FirebaseAuthClient {
  FirebaseAuthClient([FirebaseAuth? auth])
    : _auth = auth ?? FirebaseAuth.instance;

  final FirebaseAuth _auth;

  /// Emits the signed-in uid, or null when signed out.
  Stream<String?> get uidChanges => _auth.authStateChanges().map((u) => u?.uid);

  Future<String> signIn(String email, String password) async {
    final cred = await _auth.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
    return cred.user!.uid;
  }

  Future<String> register(String email, String password) async {
    final cred = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    return cred.user!.uid;
  }

  /// FR-004: recover a forgotten password.
  Future<void> sendPasswordReset(String email) =>
      _auth.sendPasswordResetEmail(email: email);

  /// FR-004: change the password of the signed-in user (asks for the current one first).
  Future<void> changePassword(String current, String next) async {
    final user = _auth.currentUser!;
    await user.reauthenticateWithCredential(
      EmailAuthProvider.credential(email: user.email!, password: current),
    );
    await user.updatePassword(next);
  }

  Future<void> signOut() => _auth.signOut();
}
