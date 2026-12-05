import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:afyatech_architecture/QueueModule/Data/queue_entry_model.dart';

class QueueRepository {
  QueueRepository([FirebaseFirestore? db])
    : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _entries =>
      _db.collection('queue_entries');

  /// Live Queue Listener: Firestore pushes every change to the apps without polling (PERF-2).
  Stream<List<QueueEntryModel>> watchQueue(String queueId) => _entries
      .where('queueId', isEqualTo: queueId)
      .snapshots()
      .map(
        (s) => [
          for (final d in s.docs) QueueEntryModel.fromMap(d.id, d.data()),
        ],
      );

  /// Every queue of one branch, for a receptionist (FR-065, FR-081).
  Stream<List<QueueEntryModel>> watchBranch(String branchId) => _entries
      .where('branchId', isEqualTo: branchId)
      .snapshots()
      .map(
        (s) => [
          for (final d in s.docs) QueueEntryModel.fromMap(d.id, d.data()),
        ],
      );

  /// Patient or receptionist check-in (FR-078). Idempotent: the entry id is the booking id, so a
  /// repeated call finds the entry that already exists and returns it unchanged instead of
  /// creating a second one or failing. The check-in time is the server's (the Security Rules
  /// require it), so the entry is read back after the write.
  Future<QueueEntryModel> checkIn(QueueEntryModel entry) async {
    final ref = _entries.doc(entry.id);
    await _db.runTransaction((tx) async {
      if ((await tx.get(ref)).exists) return;
      tx.set(ref, {
        ...entry.toMap(),
        'checkedInAt': FieldValue.serverTimestamp(),
        'calledAt': null,
      });
    });
    return QueueEntryModel.fromMap(entry.id, (await ref.get()).data()!);
  }

  Future<void> update(String entryId, Map<String, dynamic> fields) =>
      _entries.doc(entryId).update(fields);

  /// waiting -> called in one transaction, so a patient is never called twice (REL-1).
  /// calledAt is the server's time (the Security Rules require it).
  Future<void> callEntry(String entryId) => _db.runTransaction((tx) async {
    final ref = _entries.doc(entryId);
    final status = (await tx.get(ref)).data()?['status'];
    if (status != QueueEntryStatus.waiting.name) {
      throw StateError('Queue entry $entryId is $status and cannot be called');
    }
    tx.update(ref, {
      'status': QueueEntryStatus.called.name,
      'calledAt': FieldValue.serverTimestamp(),
    });
  });
}
