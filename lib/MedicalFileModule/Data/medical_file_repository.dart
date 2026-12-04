import 'package:cloud_firestore/cloud_firestore.dart';

class MedicalFileRepository {
  MedicalFileRepository([FirebaseFirestore? db]) : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _files => _db.collection('medical_files');
  CollectionReference<Map<String, dynamic>> get _grants => _db.collection('medical_file_access');

  Future<Map<String, dynamic>?> getFile(String patientId) async =>
      (await _files.doc(patientId).get()).data();

  /// FR-098: the treating doctor gets access when the patient's turn arrives.
  Future<void> grantAccess(String doctorId, String patientId) =>
      _grants.doc('${doctorId}_$patientId').set({
        'doctorId': doctorId,
        'patientId': patientId,
        'grantedAt': FieldValue.serverTimestamp(),
      });

  Future<bool> hasAccess(String doctorId, String patientId) async =>
      (await _grants.doc('${doctorId}_$patientId').get()).exists;
}
