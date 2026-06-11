import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/app_config.dart';
import '../models/location_data.dart';
import '../models/speed_camera.dart';

class SpeedLimitService {
  Future<int?> getSpeedLimitForLocation(LocationData location) async {
    try {
      final response = await http.get(
        Uri.parse(
          '${AppConfig.backendBaseUrl}/api/speed-limits/nearby?'
          'latitude=${location.latitude}&'
          'longitude=${location.longitude}&'
          'radius_meters=50', // Small radius to get the closest speed limit
        ),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final speedLimits = data['speed_limits'] as List;
        
        if (speedLimits.isNotEmpty) {
          // Return the first (closest) speed limit
          return speedLimits[0]['speed_limit_kmh'] as int;
        }
      }
      
      return null;
    } catch (e) {
      print('Error fetching speed limit: $e');
      return null;
    }
  }
  Future<List<SpeedCamera>> getAllSpeedLimits(LocationData location) async {
    try {
      final response = await http.get(
        Uri.parse(
          '${AppConfig.backendBaseUrl}/api/speed-limits/nearby?'
          'latitude=${location.latitude}&'
          'longitude=${location.longitude}&'
          'radius_meters=50000&' // 50km radius to cover the city
          'limit=1000', // Fetch up to 1000 limits
        ),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final limitsList = data['speed_limits'] as List;
        
        return limitsList.map((limit) {
          return SpeedCamera(
            id: limit['id']?.toString() ?? 'sl_${DateTime.now().millisecondsSinceEpoch}_${limit.hashCode}',
            latitude: (limit['latitude'] as num).toDouble(),
            longitude: (limit['longitude'] as num).toDouble(),
            speedLimit: (limit['speed_limit_kmh'] as num).toDouble(),
            description: limit['road_name'] ?? 'Road Speed Limit',
            reportedByUserId: null, // System data
          );
        }).toList();
      }
      
      return [];
    } catch (e) {
      print('Error fetching all speed limits: $e');
      return [];
    }
  }
}
