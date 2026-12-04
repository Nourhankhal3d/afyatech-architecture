/// Port for the map provider (Google Maps). Replacing the provider changes only this client (MOD-US5).
abstract class MapsClient {
  Future<Duration> travelTime({
    required double fromLat,
    required double fromLng,
    required double toLat,
    required double toLng,
  });
}
