import 'package:cloud_firestore/cloud_firestore.dart';

class UserRepository {
  UserRepository([FirebaseFirestore? db])
    : _users = (db ?? FirebaseFirestore.instance).collection('users');

  final CollectionReference<Map<String, dynamic>> _users;

  Future<void> save(String uid, Map<String, dynamic> data) =>
      _users.doc(uid).set(data, SetOptions(merge: true));

  Future<Map<String, dynamic>?> get(String uid) async =>
      (await _users.doc(uid).get()).data();

  Stream<Map<String, dynamic>?> watch(String uid) =>
      _users.doc(uid).snapshots().map((s) => s.data());

  /// One of: patient, doctor, receptionist, administrator (FR-003).
  Future<String?> roleOf(String uid) async =>
      (await get(uid))?['role'] as String?;
}
