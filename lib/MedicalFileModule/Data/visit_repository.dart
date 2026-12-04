import 'package:cloud_firestore/cloud_firestore.dart';

class VisitRepository {
  VisitRepository([FirebaseFirestore? db])
      : _visits = (db ?? FirebaseFirestore.instance).collection('visits');

  final CollectionReference<Map<String, dynamic>> _visits;

  Future<void> save(String visitId, Map<String, dynamic> data) =>
      _visits.doc(visitId).set(data, SetOptions(merge: true));

  Future<Map<String, dynamic>?> get(String visitId) async => (await _visits.doc(visitId).get()).data();

  Future<void> update(String visitId, Map<String, dynamic> fields) => _visits.doc(visitId).update(fields);

  Future<void> markCompleted(String visitId) => _visits.doc(visitId).update({
        'status': 'completed',
        'completedAt': FieldValue.serverTimestamp(),
      });
}
