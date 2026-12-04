import 'package:cloud_firestore/cloud_firestore.dart';

class InvoiceRepository {
  InvoiceRepository([FirebaseFirestore? db])
      : _invoices = (db ?? FirebaseFirestore.instance).collection('invoices');

  final CollectionReference<Map<String, dynamic>> _invoices;

  Future<void> add(String doctorId, int amountPiasters, DateTime periodStart, DateTime periodEnd) =>
      _invoices.add({
        'doctorId': doctorId,
        'amountPiasters': amountPiasters,
        'periodStart': Timestamp.fromDate(periodStart),
        'periodEnd': Timestamp.fromDate(periodEnd),
        'paidAt': FieldValue.serverTimestamp(),
      });

  /// FR-123.
  Stream<List<Map<String, dynamic>>> watchFor(String doctorId) => _invoices
      .where('doctorId', isEqualTo: doctorId)
      .snapshots()
      .map((s) => [for (final d in s.docs) {'id': d.id, ...d.data()}]);
}
