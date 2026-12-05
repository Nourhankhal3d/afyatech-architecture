import 'package:cloud_firestore/cloud_firestore.dart';

class DoctorRepository {
  DoctorRepository([FirebaseFirestore? db])
    : _doctors = (db ?? FirebaseFirestore.instance).collection('doctors');

  final CollectionReference<Map<String, dynamic>> _doctors;

  Future<void> save(String doctorId, Map<String, dynamic> data) =>
      _doctors.doc(doctorId).set(data, SetOptions(merge: true));

  Future<String?> getStatus(String doctorId) async =>
      (await _doctors.doc(doctorId).get()).data()?['verificationStatus']
          as String?;

  Future<void> setStatus(String doctorId, String status) =>
      _doctors.doc(doctorId).update({'verificationStatus': status});

  /// Feeds the administrator's verification queue (FR-008, FR-124).
  Stream<List<Map<String, dynamic>>> watchPending() => _doctors
      .where('verificationStatus', isEqualTo: 'pending')
      .snapshots()
      .map(
        (s) => [
          for (final d in s.docs) {'id': d.id, ...d.data()},
        ],
      );

  /// Doctors a patient can book (FR-027): only approved doctors.
  Stream<List<Map<String, dynamic>>> watchApproved() => _doctors
      .where('verificationStatus', isEqualTo: 'approved')
      .snapshots()
      .map(
        (s) => [
          for (final d in s.docs) {'id': d.id, ...d.data()},
        ],
      );

  Future<Map<String, dynamic>?> get(String doctorId) async =>
      (await _doctors.doc(doctorId).get()).data();
}
