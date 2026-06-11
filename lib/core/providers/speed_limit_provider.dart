import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/location_data.dart';
import '../models/speed_camera.dart';
import '../services/speed_limit_service.dart';

final speedLimitServiceProvider = Provider<SpeedLimitService>((ref) => SpeedLimitService());

final currentSpeedLimitProvider = FutureProvider.family<int?, LocationData>((ref, location) async {
  final service = ref.read(speedLimitServiceProvider);
  return await service.getSpeedLimitForLocation(location);
});

final allSpeedLimitsProvider = FutureProvider.family<List<SpeedCamera>, LocationData>((ref, location) async {
  final service = ref.read(speedLimitServiceProvider);
  return await service.getAllSpeedLimits(location);
});
