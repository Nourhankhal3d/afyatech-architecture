import 'package:afyatech_architecture/AuditModule/Logic/audit_service.dart';
import 'package:afyatech_architecture/MedicalFileModule/Data/medical_file_repository.dart';

class AccessDeniedException implements Exception {
  const AccessDeniedException(this.message);

  final String message;

  @override
  String toString() => 'AccessDeniedException: $message';
}

class MedicalFileService {
  MedicalFileService(this._files, this._audit);

  final MedicalFileRepository _files;
  final AuditService _audit;

  /// Only the patient (own file) and the treating doctor read clinical content. A receptionist
  /// or an administrator never does (FR-099, SEC-1). Every attempt is audited before data is returned
  /// (FR-111).
  Future<Map<String, dynamic>?> open({
    required String actorId,
    required String actorRole,
    required String patientId,
  }) async {
    final allowed = await _canRead(actorId, actorRole, patientId);
    await _audit.logAccess(
      actorId: actorId,
      actorRole: actorRole,
      patientId: patientId,
      action: 'open_medical_file',
      allowed: allowed,
    );
    if (!allowed)
      throw const AccessDeniedException(
        'Not allowed to read this medical file',
      );
    return _files.getFile(patientId);
  }

  /// FR-098.
  Future<void> makeAvailableToDoctor({
    required String doctorId,
    required String patientId,
    required String bookingId,
  }) => _files.grantAccess(doctorId, patientId, bookingId);

  Future<bool> _canRead(
    String actorId,
    String actorRole,
    String patientId,
  ) async => switch (actorRole) {
    'patient' => actorId == patientId,
    'doctor' => await _files.hasAccess(actorId, patientId),
    _ => false,
  };
}
