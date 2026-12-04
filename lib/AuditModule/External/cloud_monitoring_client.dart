/// Port for cloud monitoring (health and uptime of the Firebase backend).
abstract class CloudMonitoringClient {
  Future<Map<String, Object?>> fetchHealth();
}
