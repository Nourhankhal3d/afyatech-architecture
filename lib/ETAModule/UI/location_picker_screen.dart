import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'package:afyatech_architecture/ETAModule/Logic/travel_predictor.dart';
import 'package:afyatech_architecture/app/app_colors.dart';
import 'package:afyatech_architecture/app/kit.dart';

/// Ride-hailing style location picker: the patient taps the map where they are leaving from, a
/// dashed route to the clinic is drawn, and the predicted distance, travel time and "leave at"
/// time update at once. The chosen point is returned to the caller; it is not stored anywhere.
class LocationPickerScreen extends StatefulWidget {
  const LocationPickerScreen({
    super.key,
    required this.clinic,
    required this.model,
    required this.patientsAhead,
    this.initial,
    this.showTiles = true,
  });

  final LatLng clinic;
  final SmartEta model;
  final int patientsAhead;
  final LatLng? initial;

  /// False in the screenshot harness, which has no network for map tiles.
  final bool showTiles;

  @override
  State<LocationPickerScreen> createState() => _LocationPickerScreenState();
}

class _LocationPickerScreenState extends State<LocationPickerScreen> {
  late LatLng? _from = widget.initial;

  EtaPrediction? _predict() => _from == null
      ? null
      : widget.model.predict(
          fromLat: _from!.latitude,
          fromLng: _from!.longitude,
          toLat: widget.clinic.latitude,
          toLng: widget.clinic.longitude,
          patientsAhead: widget.patientsAhead,
          now: DateTime.now(),
        );

  static String _hm(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final p = _predict();
    final now = DateTime.now();
    return Scaffold(
      appBar: AppBar(title: const Text('Where are you leaving from?')),
      body: Stack(
        children: [
          FlutterMap(
            options: MapOptions(
              initialCenter: _from ?? widget.clinic,
              initialZoom: 13,
              onTap: (_, point) => setState(() => _from = point),
            ),
            children: [
              if (widget.showTiles)
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.afyatech.afyatech_architecture',
                ),
              if (_from != null)
                PolylineLayer(
                  polylines: [
                    Polyline(
                      points: [_from!, widget.clinic],
                      color: AppColors.navigationTeal,
                      strokeWidth: 4,
                      pattern: StrokePattern.dashed(segments: const [10, 8]),
                    ),
                  ],
                ),
              MarkerLayer(
                markers: [
                  Marker(
                    point: widget.clinic,
                    width: 44,
                    height: 44,
                    child: const Icon(
                      Icons.location_on,
                      color: AppColors.burntOrange,
                      size: 40,
                    ),
                  ),
                  if (_from != null)
                    Marker(
                      point: _from!,
                      width: 28,
                      height: 28,
                      child: Container(
                        decoration: BoxDecoration(
                          color: AppColors.primaryCyan,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 4),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (p == null)
                      const Text(
                        'Tap the map to set your starting point.',
                        style: TextStyle(color: AppColors.textLight),
                      )
                    else ...[
                      Row(
                        children: [
                          _stat(
                            'Distance',
                            '${p.distanceKm.toStringAsFixed(1)} km',
                          ),
                          _stat('Travel time', '${p.travel.inMinutes} min'),
                          _stat(
                            'Leave at',
                            p.leaveNow(now) ? 'Now' : _hm(p.leaveAt),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Estimate from distance, time of day and the people ahead of you in the queue.',
                        style: TextStyle(
                          color: AppColors.textLight,
                          fontSize: 12,
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    OrangeButton(
                      label: 'Confirm Location',
                      onPressed: _from == null
                          ? null
                          : () => Navigator.of(context).pop(_from),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _stat(String label, String value) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: AppColors.textLight, fontSize: 12),
        ),
        Text(
          value,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 18,
            color: AppColors.navigationTeal,
          ),
        ),
      ],
    ),
  );
}
