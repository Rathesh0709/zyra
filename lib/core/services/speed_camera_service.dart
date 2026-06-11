import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/app_config.dart';
import '../models/speed_camera.dart';
import '../models/location_data.dart';
import 'auth_service.dart';

class SpeedCameraService {
  final AuthService _authService = AuthService();

  Future<List<SpeedCamera>> getNearbyCameras(LocationData location, {double radiusMeters = 5000, int limit = 200}) async {
    try {
      final response = await http.get(
        Uri.parse(
          '${AppConfig.backendBaseUrl}/api/cameras/nearby?'
          'latitude=${location.latitude}&'
          'longitude=${location.longitude}&'
          'radius_meters=$radiusMeters&'
          'limit=$limit',
        ),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final camerasList = data['cameras'] as List;
        final parsed = _parseCameraList(camerasList);
        print('DEBUG: Found ${parsed.length} cameras within ${radiusMeters}m of (${location.latitude}, ${location.longitude})');
        return parsed;
      } else {
        print('ERROR: Failed to fetch cameras: ${response.statusCode} - ${response.body}');
        return [];
      }
    } catch (e) {
      print('ERROR fetching cameras: $e');
      return [];
    }
  }

  static List<SpeedCamera> _parseCameraList(List<dynamic> camerasList) {
    return camerasList.map((camera) {
      return SpeedCamera(
        id: camera['id'],
        latitude: (camera['latitude'] as num).toDouble(),
        longitude: (camera['longitude'] as num).toDouble(),
        speedLimit: (camera['speed_limit_kmh'] as num).toDouble(),
        description: camera['notes'] ?? camera['camera_type'] ?? 'Speed Camera',
        reportedByUserId: camera['reported_by'] as String?,
      );
    }).toList();
  }

  Future<List<SpeedCamera>> getAllCameras() async {
    try {
      // Fetch cameras with a large radius (50km) to get all cameras
      // In production, you might want a separate endpoint for all cameras
      final response = await http.get(
        Uri.parse(
          '${AppConfig.backendBaseUrl}/api/cameras/nearby?'
          'latitude=13.0827&' // Chennai center
          'longitude=80.2707&'
          'radius_meters=50000&'
          'limit=500',
        ),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final camerasList = data['cameras'] as List;
        return _parseCameraList(camerasList);
      } else {
        print('Error fetching all cameras: ${response.statusCode}');
        return [];
      }
    } catch (e) {
      print('Error fetching all cameras: $e');
      return [];
    }
  }

  Future<SpeedCamera?> createCamera({
    required double latitude,
    required double longitude,
    required int speedLimitKmh,
    String cameraType = 'fixed',
    int? directionDegrees,
    String? notes,
  }) async {
    try {
      final token = await _authService.getToken();
      if (token == null) {
        throw Exception('Not authenticated');
      }

      final response = await http.post(
        Uri.parse('${AppConfig.backendBaseUrl}/api/cameras'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'latitude': latitude,
          'longitude': longitude,
          'speed_limit_kmh': speedLimitKmh,
          'camera_type': cameraType,
          if (directionDegrees != null) 'direction_degrees': directionDegrees,
          if (notes != null && notes.isNotEmpty) 'notes': notes,
        }),
      );

      if (response.statusCode == 201) {
        final camera = jsonDecode(response.body);
        return SpeedCamera(
          id: camera['id'],
          latitude: (camera['latitude'] as num).toDouble(),
          longitude: (camera['longitude'] as num).toDouble(),
          speedLimit: (camera['speed_limit_kmh'] as num).toDouble(),
          description: camera['notes'] ?? camera['camera_type'] ?? 'Speed Camera',
          reportedByUserId: camera['reported_by'] as String?,
        );
      } else {
        final error = jsonDecode(response.body);
        throw Exception(error['detail'] ?? 'Failed to create camera');
      }
    } catch (e) {
      print('Error creating camera: $e');
      rethrow;
    }
  }

  /// Delete a speed camera. Only works for cameras you added (reported_by matches your user id).
  Future<void> deleteCamera(String cameraId) async {
    final token = await _authService.getToken();
    if (token == null) {
      throw Exception('Not authenticated');
    }
    final response = await http.delete(
      Uri.parse('${AppConfig.backendBaseUrl}/api/cameras/$cameraId'),
      headers: {
        'Authorization': 'Bearer $token',
      },
    );
    if (response.statusCode == 204) return;
    if (response.statusCode == 403) {
      throw Exception('You can only delete cameras you added');
    }
    if (response.statusCode == 404) {
      throw Exception('Camera not found');
    }
    final body = response.body;
    try {
      final err = jsonDecode(body);
      throw Exception(err['detail'] ?? 'Failed to delete camera');
    } catch (_) {
      throw Exception(body.isNotEmpty ? body : 'Failed to delete camera');
    }
  }
}
