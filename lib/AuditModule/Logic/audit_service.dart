import 'package:afyatech_architecture/AuditModule/Data/audit_log_repository.dart';

class AuditService {
  AuditService(this._logs);

  final AuditLogRepository _logs;

  /// FR-111: every access to a medical file, allowed or denied, is written to the audit log.
  Future<void> logAccess({
    required String actorId,
    required String actorRole,
    required String patientId,
    required String action,
    required bool allowed,
  }) =>
      _logs.append({
        'actorId': actorId,
        'actorRole': actorRole,
        'patientId': patientId,
        'action': action,
        'allowed': allowed,
      });
}
