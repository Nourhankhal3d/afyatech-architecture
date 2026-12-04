import 'package:afyatech_architecture/AuditModule/External/cloud_monitoring_client.dart';

class MonitoringService {
  MonitoringService(this._client);

  final CloudMonitoringClient _client;

  /// FR-126: system monitoring for the administrator console.
  Future<Map<String, Object?>> status() => _client.fetchHealth();
}
