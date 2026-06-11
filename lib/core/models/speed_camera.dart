import 'package:equatable/equatable.dart';

class SpeedCamera extends Equatable {
  final String id;
  final double latitude;
  final double longitude;
  final double speedLimit; // in km/h
  final String? description;
  final double? distance; // distance from user in meters
  /// User ID (UUID) of who added this camera; null for imported/admin cameras. Used for delete.
  final String? reportedByUserId;

  const SpeedCamera({
    required this.id,
    required this.latitude,
    required this.longitude,
    required this.speedLimit,
    this.description,
    this.distance,
    this.reportedByUserId,
  });

  SpeedCamera copyWith({
    String? id,
    double? latitude,
    double? longitude,
    double? speedLimit,
    String? description,
    double? distance,
    String? reportedByUserId,
  }) {
    return SpeedCamera(
      id: id ?? this.id,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      speedLimit: speedLimit ?? this.speedLimit,
      description: description ?? this.description,
      distance: distance ?? this.distance,
      reportedByUserId: reportedByUserId ?? this.reportedByUserId,
    );
  }

  @override
  List<Object?> get props => [id, latitude, longitude, speedLimit, description, distance, reportedByUserId];
}
