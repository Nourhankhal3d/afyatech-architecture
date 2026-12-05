import 'package:cloud_firestore/cloud_firestore.dart';

/// Read-only: invoices are written by trusted server code only (the rules refuse client writes).
class InvoiceRepository {
  InvoiceRepository([FirebaseFirestore? db])
    : _invoices = (db ?? FirebaseFirestore.instance).collection('invoices');

  final CollectionReference<Map<String, dynamic>> _invoices;

  /// FR-123.
  Stream<List<Map<String, dynamic>>> watchFor(String doctorId) => _invoices
      .where('doctorId', isEqualTo: doctorId)
      .snapshots()
      .map(
        (s) => [
          for (final d in s.docs) {'id': d.id, ...d.data()},
        ],
      );
}
