import 'package:equatable/equatable.dart';

class LocationData extends Equatable {
  final double latitude;
  final double longitude;
  final double? speed; // in m/s
  final double? heading;
  final DateTime timestamp;

  const LocationData({
    required this.latitude,
    required this.longitude,
    this.speed,
    this.heading,
    required this.timestamp,
  });

  @override
  List<Object?> get props => [latitude, longitude, speed, heading, timestamp];
}
