import 'package:cloud_firestore/cloud_firestore.dart';

class ClinicRepository {
  ClinicRepository([FirebaseFirestore? db])
    : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _branches =>
      _db.collection('branches');
  CollectionReference<Map<String, dynamic>> get _doctorBranches =>
      _db.collection('doctor_branches');
  CollectionReference<Map<String, dynamic>> get _ratings =>
      _db.collection('ratings');

  String newBranchId() => _branches.doc().id;

  Future<void> saveBranch(String branchId, Map<String, dynamic> data) =>
      _branches.doc(branchId).set(data, SetOptions(merge: true));

  Future<Map<String, dynamic>?> getBranch(String branchId) async =>
      (await _branches.doc(branchId).get()).data();

  /// DoctorBranch holds price, duration and payment methods (FR-018 to FR-021).
  Future<void> saveDoctorBranch(
    String doctorId,
    String branchId,
    Map<String, dynamic> data,
  ) => _doctorBranches
      .doc('${doctorId}_$branchId')
      .set(data, SetOptions(merge: true));

  Future<Map<String, dynamic>?> getDoctorBranch(
    String doctorId,
    String branchId,
  ) async => (await _doctorBranches.doc('${doctorId}_$branchId').get()).data();

  /// One rating per visit, so editing a rating overwrites it (FR-108, FR-109).
  Future<void> saveRating(String visitId, Map<String, dynamic> data) =>
      _ratings.doc(visitId).set(data, SetOptions(merge: true));

  Future<List<int>> scoresOf(String doctorId) async {
    final snap = await _ratings.where('doctorId', isEqualTo: doctorId).get();
    return [for (final d in snap.docs) (d.data()['score'] as num).toInt()];
  }

  /// Average score and count per doctor, for ranking the doctor list (one read for all doctors).
  Future<Map<String, ({double average, int count})>> ratingSummaries() async {
    final snap = await _ratings.get();
    final by = <String, List<int>>{};
    for (final d in snap.docs) {
      final id = d.data()['doctorId'];
      final sc = d.data()['score'];
      if (id is String && sc is num) (by[id] ??= []).add(sc.toInt());
    }
    return {
      for (final e in by.entries)
        e.key: (
          average: e.value.reduce((a, b) => a + b) / e.value.length,
          count: e.value.length,
        ),
    };
  }

  /// FR-110: the ratings of a doctor with their comments, for the reviews list.
  Future<List<Map<String, dynamic>>> reviewsOf(String doctorId) async {
    final snap = await _ratings.where('doctorId', isEqualTo: doctorId).get();
    return [for (final d in snap.docs) d.data()];
  }

  /// Branch list for pickers (readable by any signed-in user; written by an administrator).
  Stream<List<Map<String, dynamic>>> watchBranches() =>
      _branches.snapshots().map(
        (s) => [
          for (final d in s.docs) {'id': d.id, ...d.data()},
        ],
      );
}
