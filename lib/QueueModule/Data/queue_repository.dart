import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:afyatech_architecture/QueueModule/Data/queue_entry_model.dart';

class QueueRepository {
  QueueRepository([FirebaseFirestore? db]) : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _entries => _db.collection('queue_entries');

  /// Live Queue Listener: Firestore pushes every change to the apps without polling (PERF-2).
  Stream<List<QueueEntryModel>> watchQueue(String queueId) => _entries
      .where('queueId', isEqualTo: queueId)
      .snapshots()
      .map((s) => [for (final d in s.docs) QueueEntryModel.fromMap(d.id, d.data())]);

  Future<void> save(QueueEntryModel entry) => _entries.doc(entry.id).set(entry.toMap());

  Future<void> update(String entryId, Map<String, dynamic> fields) =>
      _entries.doc(entryId).update(fields);

  /// waiting -> called in one transaction, so a patient is never called twice (REL-1).
  Future<void> callEntry(String entryId, DateTime now) => _db.runTransaction((tx) async {
        final ref = _entries.doc(entryId);
        final status = (await tx.get(ref)).data()?['status'];
        if (status != QueueEntryStatus.waiting.name) {
          throw StateError('Queue entry $entryId is $status and cannot be called');
        }
        tx.update(ref, {
          'status': QueueEntryStatus.called.name,
          'calledAt': Timestamp.fromDate(now),
        });
      });
}
