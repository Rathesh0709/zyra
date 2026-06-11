import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../models/route_data.dart';
import '../models/location_data.dart';

/// Map service for route calculation using OSRM (Open Source Routing Machine)
/// Routes strictly follow drivable roads and avoid water, forests, and restricted areas
class MapService {
  static const String _osrmBaseUrl = 'https://router.project-osrm.org';
  
  Future<RouteData?> calculateRoute(
    LocationData origin,
    LocationData destination,
  ) async {
    try {
      final route = await _calculateRouteViaOSRM(origin, destination);
      if (route != null && route.polylinePoints.isNotEmpty) {
        return route;
      }
    } catch (e) {
      print('OSRM routing error: $e');
      return null;
    }
    
    return null;
  }

  /// Calculate route using OSRM (Open Source Routing Machine)
  /// OSRM provides routes that strictly follow drivable roads
  Future<RouteData?> _calculateRouteViaOSRM(
    LocationData origin,
    LocationData destination,
  ) async {
    try {
      // OSRM API format: /route/v1/driving/{lng1},{lat1};{lng2},{lat2}
      // Note: OSRM uses longitude,latitude order (not lat,lng)
      final path = '/route/v1/driving/${origin.longitude},${origin.latitude};${destination.longitude},${destination.latitude}';
      final uri = Uri.parse('$_osrmBaseUrl$path').replace(queryParameters: {
        'overview': 'full',
        'geometries': 'polyline',
      });

      final resp = await http.get(uri).timeout(const Duration(seconds: 15));
      
      if (resp.statusCode != 200) {
        print('OSRM API returned status: ${resp.statusCode}');
        print('Response body: ${resp.body}');
        return null;
      }

      final json = jsonDecode(resp.body) as Map<String, dynamic>;
      final code = json['code'] as String?;
      
      if (code != 'Ok') {
        print('OSRM API code: $code');
        if (code == 'NoRoute') {
          print('No route found between origin and destination');
        } else if (code == 'NoSegment') {
          print('No road segment found near origin or destination');
        }
        return null;
      }

      final routes = (json['routes'] as List).cast<Map<String, dynamic>>();
      if (routes.isEmpty) {
        print('OSRM returned empty routes array');
        return null;
      }

      final route0 = routes.first;
      
      // Extract geometry (encoded polyline)
      final geometry = route0['geometry'] as String?;
      if (geometry == null || geometry.isEmpty) {
        print('OSRM route missing geometry');
        return null;
      }

      // Decode OSRM polyline (Google polyline5 format; coordinates decode as lat,lng)
      final points = _decodeOSRMPolyline5(geometry);

      // Extract distance and duration
      final distanceMeters = (route0['distance'] as num?)?.toDouble() ?? 0;
      final durationSeconds = (route0['duration'] as num?)?.toDouble() ?? 0;

      if (distanceMeters <= 0) {
        // Fallback to calculated distance if OSRM doesn't provide it
        final calculatedDistance = _calculateDistance(
          origin.latitude,
          origin.longitude,
          destination.latitude,
          destination.longitude,
        );
        print('OSRM distance was 0, using calculated distance: $calculatedDistance');
        return null; // Don't use fallback, OSRM should always provide distance
      }

      return RouteData(
        polylinePoints: points,
        distance: distanceMeters,
        duration: durationSeconds > 0 ? durationSeconds : (distanceMeters / 1000) / 50 * 3600,
      );
    } catch (e, stackTrace) {
      print('OSRM routing error: $e');
      print('Stack trace: $stackTrace');
      return null;
    }
  }

  /// Decode OSRM polyline with precision 5 (`geometries=polyline`).
  ///
  /// Important: While OSRM coordinates in URL/path parameters use `lng,lat`,
  /// the encoded polyline returned by OSRM follows Google's polyline encoding
  /// and decodes in `(lat, lng)` order with precision 5.
  List<LatLng> _decodeOSRMPolyline5(String encoded) {
    int index = 0;
    int lat = 0;
    int lng = 0;
    final coordinates = <LatLng>[];

    while (index < encoded.length) {
      // Decode latitude
      int b;
      int shift = 0;
      int result = 0;
      do {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20);
      final dlat = (result & 1) != 0 ? ~(result >> 1) : (result >> 1);
      lat += dlat;

      // Decode longitude
      shift = 0;
      result = 0;
      do {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20);
      final dlng = (result & 1) != 0 ? ~(result >> 1) : (result >> 1);
      lng += dlng;

      coordinates.add(LatLng(lat / 1e5, lng / 1e5));
    }

    return coordinates;
  }


  double _calculateDistance(double lat1, double lon1, double lat2, double lon2) {
    return Geolocator.distanceBetween(lat1, lon1, lat2, lon2);
  }
}
