import 'package:cloud_firestore/cloud_firestore.dart';

class MedicalFileRepository {
  MedicalFileRepository([FirebaseFirestore? db])
    : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _files =>
      _db.collection('medical_files');
  CollectionReference<Map<String, dynamic>> get _grants =>
      _db.collection('medical_file_access');

  Future<Map<String, dynamic>?> getFile(String patientId) async =>
      (await _files.doc(patientId).get()).data();

  /// FR-098: the treating doctor gets access when the patient's turn arrives.
  /// [bookingId] is the proof the Security Rules check: the booking must belong to this
  /// doctor and patient and its queue entry must be 'called'.
  Future<void> grantAccess(
    String doctorId,
    String patientId,
    String bookingId,
  ) => _grants.doc('${doctorId}_$patientId').set({
    'doctorId': doctorId,
    'patientId': patientId,
    'bookingId': bookingId,
    'grantedAt': FieldValue.serverTimestamp(),
  });

  Future<bool> hasAccess(String doctorId, String patientId) async =>
      (await _grants.doc('${doctorId}_$patientId').get()).exists;
}
