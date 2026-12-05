import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:afyatech_architecture/BookingModule/Data/booking_model.dart';

class SlotTakenException implements Exception {
  const SlotTakenException();
  @override
  String toString() => 'SlotTakenException: the slot is no longer free';
}

/// Holding and cancelling are one Firestore transaction on the booking and its slot, so two
/// patients cannot hold the same slot (REL-1). Confirming and expiring are server-only (Cloud
/// Functions), so they are not here.
class BookingRepository {
  BookingRepository([FirebaseFirestore? db])
    : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _bookings =>
      _db.collection('bookings');
  CollectionReference<Map<String, dynamic>> get _slots =>
      _db.collection('slots');

  String newId() => _bookings.doc().id;

  /// Creates the booking and marks its slot as held, or throws [SlotTakenException].
  Future<void> holdSlot(Booking b) => _db.runTransaction((tx) async {
    final slotRef = _slots.doc(b.slotId);
    final slot = await tx.get(slotRef);
    if (!slot.exists || slot.data()!['status'] != 'free')
      throw const SlotTakenException();
    tx.update(slotRef, {'status': 'held', 'bookingId': b.id});
    tx.set(_bookings.doc(b.id), {
      ...b.toMap(),
      'heldAt': FieldValue.serverTimestamp(),
    });
  });

  /// paymentPending | confirmed -> cancelled and the slot is freed (FR-046, FR-048).
  Future<void> cancel(String bookingId) => _end(
    bookingId,
    BookingStatus.cancelled,
    {BookingStatus.paymentPending, BookingStatus.confirmed},
  );

  Future<void> _end(
    String bookingId,
    BookingStatus to,
    Set<BookingStatus> from,
  ) => _db.runTransaction((tx) async {
    final ref = _bookings.doc(bookingId);
    final data = (await tx.get(ref)).data();
    if (data == null || !from.map((s) => s.name).contains(data['status']))
      return;
    tx.update(ref, {'status': to.name});
    tx.update(_slots.doc(data['slotId'] as String), {
      'status': 'free',
      'bookingId': FieldValue.delete(),
    });
  });

  /// The patient's own bookings (the rules allow a list query only for the caller's own).
  Stream<List<Booking>> watchForPatient(String patientId) => _bookings
      .where('patientId', isEqualTo: patientId)
      .snapshots()
      .map((s) => [for (final d in s.docs) Booking.fromMap(d.id, d.data())]);

  /// Live view of one booking, so the UI shows the status the server wrote.
  Stream<Booking?> watchOne(String bookingId) => _bookings
      .doc(bookingId)
      .snapshots()
      .map((d) => d.data() == null ? null : Booking.fromMap(d.id, d.data()!));

  /// A receptionist's list of one branch's bookings. The rules require the query to be limited
  /// to a branch the receptionist works at.
  Stream<List<Booking>> watchForBranch(String branchId) => _bookings
      .where('branchId', isEqualTo: branchId)
      .snapshots()
      .map((s) => [for (final d in s.docs) Booking.fromMap(d.id, d.data())]);
}
