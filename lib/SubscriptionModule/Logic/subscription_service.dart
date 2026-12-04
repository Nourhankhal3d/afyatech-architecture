import 'package:afyatech_architecture/SubscriptionModule/Data/invoice_repository.dart';
import 'package:afyatech_architecture/SubscriptionModule/Data/subscription_repository.dart';

enum SubscriptionStatus { freePeriod, active, suspended }

class SubscriptionService {
  SubscriptionService(this._subs, this._invoices);

  final SubscriptionRepository _subs;
  final InvoiceRepository _invoices;

  /// FR-117.
  static const freeMonths = 3;

  /// FR-118: about 500 EGP per month.
  static const monthlyFeePiasters = 50000;

  static DateTime _addMonths(DateTime d, int months) => DateTime(d.year, d.month + months, d.day);

  /// FR-117 to FR-119 and FR-122.
  SubscriptionStatus statusFor(Subscription s, DateTime now) {
    if (now.isBefore(_addMonths(s.startDate, freeMonths))) return SubscriptionStatus.freePeriod;
    final paidUntil = s.paidUntil;
    if (paidUntil != null && now.isBefore(paidUntil)) return SubscriptionStatus.active;
    return SubscriptionStatus.suspended;
  }

  /// Starts the free period when a doctor is approved.
  Future<void> start(String doctorId, DateTime now) =>
      _subs.save(Subscription(doctorId: doctorId, startDate: now));

  /// FR-120: called after the subscription payment is confirmed. Access is restored
  /// because the status becomes active again.
  Future<void> onPaymentConfirmed(String doctorId, DateTime now) async {
    final s = await _subs.get(doctorId);
    if (s == null) throw StateError('No subscription for doctor $doctorId');
    final freeEnd = _addMonths(s.startDate, freeMonths);
    final base = [freeEnd, s.paidUntil ?? freeEnd, now].reduce((a, b) => a.isAfter(b) ? a : b);
    final until = _addMonths(base, 1);
    await _subs.save(Subscription(doctorId: doctorId, startDate: s.startDate, paidUntil: until));
    await _invoices.add(doctorId, monthlyFeePiasters, base, until);
  }
}
