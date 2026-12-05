/// Who is signed in, as recorded by the server in `users/{uid}` (never chosen by the client).
class Session {
  const Session({
    required this.uid,
    required this.role,
    this.branchIds = const [],
    this.email,
  });

  final String uid;

  /// Lowercase: patient, doctor, receptionist or administrator.
  final String role;
  final List<String> branchIds;
  final String? email;

  static Session? fromUser(
    String uid,
    Map<String, dynamic>? user, {
    String? email,
  }) {
    final role = user?['role'];
    if (role is! String) return null;
    final branches = user?['branchIds'];
    return Session(
      uid: uid,
      role: role.toLowerCase(),
      branchIds: branches is List
          ? [
              for (final b in branches)
                if (b is String) b,
            ]
          : const [],
      email: email,
    );
  }
}
