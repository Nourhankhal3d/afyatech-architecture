import 'package:cloud_firestore/cloud_firestore.dart';

typedef TimeRange = ({DateTime start, DateTime end});

class SlotRepository {
  SlotRepository([FirebaseFirestore? db])
    : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _slots =>
      _db.collection('slots');

  /// Writes new free slots and skips slots that already exist, so regenerating a
  /// schedule never frees a booked slot (FR-024).
  Future<void> saveAll(
    String doctorId,
    String branchId,
    List<TimeRange> slots,
  ) {
    return _db.runTransaction((tx) async {
      final refs = [
        for (final s in slots)
          _slots.doc(
            '${doctorId}_${branchId}_${s.start.millisecondsSinceEpoch}',
          ),
      ];
      final snaps = [for (final r in refs) await tx.get(r)];
      for (var i = 0; i < slots.length; i++) {
        if (snaps[i].exists) continue;
        tx.set(refs[i], {
          'doctorId': doctorId,
          'branchId': branchId,
          'start': Timestamp.fromDate(slots[i].start),
          'end': Timestamp.fromDate(slots[i].end),
          'status': 'free',
        });
      }
    });
  }

  /// Live free slots for a doctor profile (FR-031, FR-032).
  /// Needs the composite index declared in firestore.indexes.json.
  Stream<List<Map<String, dynamic>>> watchFree(
    String doctorId,
    String branchId,
    DateTime from,
  ) => _slots
      .where('doctorId', isEqualTo: doctorId)
      .where('branchId', isEqualTo: branchId)
      .where('status', isEqualTo: 'free')
      .where('start', isGreaterThanOrEqualTo: Timestamp.fromDate(from))
      .orderBy('start')
      .snapshots()
      .map(
        (s) => [
          for (final d in s.docs) {'id': d.id, ...d.data()},
        ],
      );

  /// Free future slots of a doctor over all branches (the branch is on each slot).
  /// Needs the (doctorId, status, start) index in firestore.indexes.json.
  Stream<List<Map<String, dynamic>>> watchFreeForDoctor(
    String doctorId,
    DateTime from,
  ) => _slots
      .where('doctorId', isEqualTo: doctorId)
      .where('status', isEqualTo: 'free')
      .where('start', isGreaterThanOrEqualTo: Timestamp.fromDate(from))
      .orderBy('start')
      .snapshots()
      .map(
        (s) => [
          for (final d in s.docs) {'id': d.id, ...d.data()},
        ],
      );
}
