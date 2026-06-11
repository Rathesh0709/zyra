import 'package:equatable/equatable.dart';

enum HazardType {
  pedestrian,
  vehicle,
  obstacle,
  animal,
  construction,
}

class HazardDetection extends Equatable {
  final String id;
  final HazardType type;
  final double confidence;
  final double? distance; // in meters
  final String? description;

  const HazardDetection({
    required this.id,
    required this.type,
    required this.confidence,
    this.distance,
    this.description,
  });

  @override
  List<Object?> get props => [id, type, confidence, distance, description];
}
