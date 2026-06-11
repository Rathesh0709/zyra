import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import '../models/speed_camera.dart';
import '../models/location_data.dart';
import '../services/speed_camera_service.dart';

final speedCameraServiceProvider = Provider<SpeedCameraService>((ref) => SpeedCameraService());

/// Nearby speed cameras within 1 km, with distance from current location (sorted by distance).
final nearbyCamerasProvider = FutureProvider.family<List<SpeedCamera>, LocationData>((ref, location) async {
  const radiusMeters = 1000.0; // 1 km for home and navigation alerts
  final service = ref.read(speedCameraServiceProvider);
  final list = await service.getNearbyCameras(location, radiusMeters: radiusMeters);
  final withDistance = list.map((c) {
    final dist = Geolocator.distanceBetween(
      location.latitude,
      location.longitude,
      c.latitude,
      c.longitude,
    );
    return c.copyWith(distance: dist);
  }).toList();
  withDistance.sort((a, b) => (a.distance ?? double.infinity).compareTo(b.distance ?? double.infinity));
  if (withDistance.isNotEmpty) {
    print('DEBUG: Closest camera is ${withDistance.first.distance?.round()}m away (limit: ${withDistance.first.speedLimit}km/h)');
  }
  return withDistance;
});

final allCamerasProvider = FutureProvider<List<SpeedCamera>>((ref) async {
  final service = ref.read(speedCameraServiceProvider);
  return await service.getAllCameras();
});
