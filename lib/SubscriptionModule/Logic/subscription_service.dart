import 'package:afyatech_architecture/SubscriptionModule/Data/subscription_repository.dart';

enum SubscriptionStatus { freePeriod, active, suspended }

/// Read-only on the client (FR-122). Creating a subscription, taking the monthly payment, issuing
/// the invoice and restoring access (FR-117 to FR-121) must be done by trusted server code, and
/// they are not implemented: the documents leave the fee, the start event and what "suspended"
/// blocks undecided (see functions/README.md, "Subscriptions and invoices").
class SubscriptionService {
  SubscriptionService(this._subs);

  final SubscriptionRepository _subs;

  /// FR-117.
  static const freeMonths = 3;

  static DateTime _addMonths(DateTime d, int months) =>
      DateTime(d.year, d.month + months, d.day);

  /// FR-117 to FR-119 and FR-122.
  SubscriptionStatus statusFor(Subscription s, DateTime now) {
    if (now.isBefore(_addMonths(s.startDate, freeMonths)))
      return SubscriptionStatus.freePeriod;
    final paidUntil = s.paidUntil;
    if (paidUntil != null && now.isBefore(paidUntil))
      return SubscriptionStatus.active;
    return SubscriptionStatus.suspended;
  }

  /// FR-122: null when the server has not created a subscription for this doctor.
  Future<SubscriptionStatus?> statusOf(String doctorId, DateTime now) async {
    final s = await _subs.get(doctorId);
    return s == null ? null : statusFor(s, now);
  }
}
