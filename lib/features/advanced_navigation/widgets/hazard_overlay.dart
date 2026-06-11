import 'package:flutter/material.dart';
import '../../../core/models/hazard_detection.dart';

class HazardOverlay extends StatelessWidget {
  final List<HazardDetection> hazards;

  const HazardOverlay({
    super.key,
    required this.hazards,
  });

  IconData _getHazardIcon(HazardType type) {
    switch (type) {
      case HazardType.pedestrian:
        return Icons.directions_walk;
      case HazardType.vehicle:
        return Icons.directions_car;
      case HazardType.obstacle:
        return Icons.warning;
      case HazardType.animal:
        return Icons.pets;
      case HazardType.construction:
        return Icons.construction;
    }
  }

  Color _getHazardColor(HazardType type) {
    switch (type) {
      case HazardType.pedestrian:
        return Colors.red;
      case HazardType.vehicle:
        return Colors.orange;
      case HazardType.obstacle:
        return Colors.yellow;
      case HazardType.animal:
        return Colors.brown;
      case HazardType.construction:
        return Colors.amber;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (hazards.isEmpty) {
      return const SizedBox.shrink();
    }

    return Container(
      constraints: const BoxConstraints(maxWidth: 200),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: hazards.map((hazard) {
          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _getHazardColor(hazard.type).withOpacity(0.9),
              borderRadius: BorderRadius.circular(8),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.3),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  _getHazardIcon(hazard.type),
                  color: Colors.white,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        hazard.description ?? hazard.type.name,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (hazard.distance != null)
                        Text(
                          '${hazard.distance!.round()}m',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }
}
