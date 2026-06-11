import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/location_data.dart';
import '../services/location_service.dart';

final locationServiceProvider = Provider<LocationService>((ref) {
  final service = LocationService();
  ref.onDispose(() => service.dispose());
  return service;
});

final locationProvider = StreamProvider<LocationData>((ref) {
  final service = ref.read(locationServiceProvider);
  return service.locationStream;
});

final currentLocationProvider = FutureProvider<LocationData?>((ref) async {
  final service = ref.read(locationServiceProvider);
  return await service.getCurrentLocation();
});

final locationPermissionProvider = FutureProvider<bool>((ref) async {
  final service = ref.read(locationServiceProvider);
  return await service.requestPermission();
});
