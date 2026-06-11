import 'package:equatable/equatable.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

class RouteData extends Equatable {
  final List<LatLng> polylinePoints;
  final double distance; // in meters
  final double duration; // in seconds
  final String? instructions;

  const RouteData({
    required this.polylinePoints,
    required this.distance,
    required this.duration,
    this.instructions,
  });

  @override
  List<Object?> get props => [polylinePoints, distance, duration, instructions];
}
