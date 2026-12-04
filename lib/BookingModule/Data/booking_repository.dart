import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:afyatech_architecture/BookingModule/Data/booking_model.dart';

class SlotTakenException implements Exception {
  const SlotTakenException();
  @override
  String toString() => 'SlotTakenException: the slot is no longer free';
}

/// Every state change is one Firestore transaction on the booking and its slot,
/// so two patients cannot hold the same slot (REL-1).
class BookingRepository {
  BookingRepository([FirebaseFirestore? db]) : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _bookings => _db.collection('bookings');
  CollectionReference<Map<String, dynamic>> get _slots => _db.collection('slots');

  String newId() => _bookings.doc().id;

  /// Creates the booking and marks its slot as held, or throws [SlotTakenException].
  Future<void> holdSlot(Booking b) => _db.runTransaction((tx) async {
        final slotRef = _slots.doc(b.slotId);
        final slot = await tx.get(slotRef);
        if (!slot.exists || slot.data()!['status'] != 'free') throw const SlotTakenException();
        tx.update(slotRef, {'status': 'held', 'bookingId': b.id});
        tx.set(_bookings.doc(b.id), {...b.toMap(), 'heldAt': FieldValue.serverTimestamp()});
      });

  /// paymentPending -> confirmed. Repeating the call is harmless.
  Future<void> confirm(String bookingId) => _db.runTransaction((tx) async {
        final ref = _bookings.doc(bookingId);
        final data = (await tx.get(ref)).data();
        final status = data?['status'];
        if (status == BookingStatus.confirmed.name) return;
        if (status != BookingStatus.paymentPending.name) {
          throw StateError('Booking $bookingId is $status and cannot be confirmed');
        }
        tx.update(ref, {'status': BookingStatus.confirmed.name});
        tx.update(_slots.doc(data!['slotId'] as String), {'status': 'booked'});
      });

  /// paymentPending -> expired and the slot is freed. Ignored in any other state.
  Future<void> release(String bookingId) => _end(bookingId, BookingStatus.expired, {BookingStatus.paymentPending});

  /// paymentPending | confirmed -> cancelled and the slot is freed (FR-046, FR-048).
  Future<void> cancel(String bookingId) =>
      _end(bookingId, BookingStatus.cancelled, {BookingStatus.paymentPending, BookingStatus.confirmed});

  Future<void> _end(String bookingId, BookingStatus to, Set<BookingStatus> from) =>
      _db.runTransaction((tx) async {
        final ref = _bookings.doc(bookingId);
        final data = (await tx.get(ref)).data();
        if (data == null || !from.map((s) => s.name).contains(data['status'])) return;
        tx.update(ref, {'status': to.name});
        tx.update(_slots.doc(data['slotId'] as String), {
          'status': 'free',
          'bookingId': FieldValue.delete(),
        });
      });

  /// Bookings still paymentPending whose hold started at or before [heldBefore] (server time),
  /// that is `now - holdDuration`. Needs the (status, heldAt) index in firestore.indexes.json.
  Future<List<Booking>> findExpiredHolds(DateTime heldBefore) async {
    final snap = await _bookings
        .where('status', isEqualTo: BookingStatus.paymentPending.name)
        .where('heldAt', isLessThanOrEqualTo: Timestamp.fromDate(heldBefore))
        .get();
    return [for (final d in snap.docs) Booking.fromMap(d.id, d.data())];
  }
}
