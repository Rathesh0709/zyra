import 'dart:async';
import 'package:geolocator/geolocator.dart';
import '../models/location_data.dart';

class LocationService {
  StreamSubscription<Position>? _positionStream;
  final _locationController = StreamController<LocationData>.broadcast();
  Position? _lastPosition;

  Stream<LocationData> get locationStream => _locationController.stream;

  Future<bool> requestPermission() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return false;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        return false;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      return false;
    }

    return true;
  }

  Future<LocationData?> getCurrentLocation() async {
    try {
      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      final filteredSpeed = _filterSpeed(position);
      
      return LocationData(
        latitude: position.latitude,
        longitude: position.longitude,
        speed: filteredSpeed,
        heading: position.heading,
        timestamp: position.timestamp,
      );
    } catch (e) {
      return null;
    }
  }

  void startLocationUpdates() {
    _positionStream = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 10, // Update every 10 meters
      ),
    ).listen((Position position) {
      final filteredSpeed = _filterSpeed(position);
      
      _locationController.add(LocationData(
        latitude: position.latitude,
        longitude: position.longitude,
        speed: filteredSpeed,
        heading: position.heading,
        timestamp: position.timestamp,
      ));
    });
  }

  double? _filterSpeed(Position position) {
    // Many devices report 1-3 m/s when stationary due to GPS drift.
    // We'll clamp speed to 0 when we detect minimal movement or low-confidence readings.
    final rawSpeed = position.speed;

    // Use speedAccuracy if available (Android provides this).
    // If accuracy is poor, prefer clamping small speeds.
    final speedAcc = position.speedAccuracy;
    final hasPoorSpeedAccuracy = speedAcc.isNaN ? false : speedAcc > 1.5; // m/s

    // If we didn't move meaningfully since last update, treat as stationary.
    if (_lastPosition != null) {
      final dist = Geolocator.distanceBetween(
        _lastPosition!.latitude,
        _lastPosition!.longitude,
        position.latitude,
        position.longitude,
      );
      final dtSeconds =
          position.timestamp.difference(_lastPosition!.timestamp).inMilliseconds / 1000.0;

      // If movement < 5m within ~3s, clamp to 0.
      if (dtSeconds > 0 && dtSeconds <= 3.5 && dist < 5) {
        _lastPosition = position;
        return 0.0;
      }
    }

    _lastPosition = position;

    if (rawSpeed.isNaN || rawSpeed.isInfinite) return 0.0;

    // Clamp very small speeds; if speed accuracy is poor, clamp a bit more aggressively.
    final threshold = hasPoorSpeedAccuracy ? 2.5 : 1.5; // m/s (~9km/h vs ~5km/h)
    if (rawSpeed < threshold) return 0.0;
    return rawSpeed;
  }

  void stopLocationUpdates() {
    _positionStream?.cancel();
    _positionStream = null;
  }

  void dispose() {
    stopLocationUpdates();
    _locationController.close();
  }
}
