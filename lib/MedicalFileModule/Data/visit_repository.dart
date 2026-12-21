import 'package:cloud_firestore/cloud_firestore.dart';

class VisitRepository {
  VisitRepository([FirebaseFirestore? db])
    : _visits = (db ?? FirebaseFirestore.instance).collection('visits');

  final CollectionReference<Map<String, dynamic>> _visits;

  Future<void> save(String visitId, Map<String, dynamic> data) =>
      _visits.doc(visitId).set(data, SetOptions(merge: true));

  Future<Map<String, dynamic>?> get(String visitId) async =>
      (await _visits.doc(visitId).get()).data();

  Future<void> update(String visitId, Map<String, dynamic> fields) =>
      _visits.doc(visitId).update(fields);

  Future<void> markCompleted(String visitId) => _visits.doc(visitId).update({
    'status': 'completed',
    'completedAt': FieldValue.serverTimestamp(),
  });

  /// The patient's own visits (diagnosis and prescription), newest first. Sorted here so no
  /// composite index is needed.
  Stream<List<Map<String, dynamic>>> watchForPatient(String patientId) =>
      _visits
          .where('patientId', isEqualTo: patientId)
          .snapshots()
          .map(
            (s) => [
              for (final d in s.docs) {...d.data(), 'id': d.id},
            ]..sort((a, b) => _at(b).compareTo(_at(a))),
          );

  static DateTime _at(Map<String, dynamic> v) =>
      ((v['completedAt'] ?? v['startedAt']) as Timestamp?)?.toDate() ??
      DateTime.fromMillisecondsSinceEpoch(0);
}
