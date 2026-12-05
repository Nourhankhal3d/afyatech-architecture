import 'package:cloud_firestore/cloud_firestore.dart';

class Subscription {
  const Subscription({required this.doctorId, required this.startDate, this.paidUntil});

  final String doctorId;
  final DateTime startDate;
  final DateTime? paidUntil;

  Map<String, dynamic> toMap() => {
        'doctorId': doctorId,
        'startDate': Timestamp.fromDate(startDate),
        'paidUntil': paidUntil == null ? null : Timestamp.fromDate(paidUntil!),
      };

  factory Subscription.fromMap(Map<String, dynamic> m) => Subscription(
        doctorId: m['doctorId'] as String,
        startDate: (m['startDate'] as Timestamp).toDate(),
        paidUntil: (m['paidUntil'] as Timestamp?)?.toDate(),
      );
}

/// Read-only: `subscriptions` is written by an administrator or trusted server code, not by the doctor.
class SubscriptionRepository {
  SubscriptionRepository([FirebaseFirestore? db])
      : _subs = (db ?? FirebaseFirestore.instance).collection('subscriptions');

  final CollectionReference<Map<String, dynamic>> _subs;

  Future<Subscription?> get(String doctorId) async {
    final data = (await _subs.doc(doctorId).get()).data();
    return data == null ? null : Subscription.fromMap(data);
  }
}
