import 'package:afyatech_architecture/IdentityModule/Data/doctor_repository.dart';

enum VerificationStatus { pending, approved, rejected }

/// Doctor verification state machine: pending -> approved | rejected,
/// rejected -> pending (resubmit). Only an administrator may approve or reject;
/// that rule is enforced by Access Control and the Firestore Security Rules.
class VerificationService {
  VerificationService(this._doctors);

  final DoctorRepository _doctors;

  static const _allowed = {
    VerificationStatus.pending: {
      VerificationStatus.approved,
      VerificationStatus.rejected,
    },
    VerificationStatus.rejected: {VerificationStatus.pending},
    VerificationStatus.approved: <VerificationStatus>{},
  };

  static bool canTransition(VerificationStatus from, VerificationStatus to) =>
      _allowed[from]!.contains(to);

  /// FR-005 to FR-007: a newly registered doctor always starts as pending.
  Future<void> register(String doctorId, Map<String, dynamic> data) =>
      _doctors.save(doctorId, {
        ...data,
        'verificationStatus': VerificationStatus.pending.name,
      });

  Future<void> approve(String doctorId) =>
      _move(doctorId, VerificationStatus.approved); // FR-009
  Future<void> reject(String doctorId) =>
      _move(doctorId, VerificationStatus.rejected); // FR-010
  Future<void> resubmit(String doctorId) =>
      _move(doctorId, VerificationStatus.pending); // FR-012

  Future<void> _move(String doctorId, VerificationStatus to) async {
    final current = await _doctors.getStatus(doctorId);
    if (current == null) throw StateError('Doctor $doctorId not found');
    final from = VerificationStatus.values.byName(current);
    if (!canTransition(from, to)) {
      throw StateError('Cannot move doctor from ${from.name} to ${to.name}');
    }
    await _doctors.setStatus(doctorId, to.name);
  }
}
