import 'package:flutter/material.dart';
import '../../../core/models/hazard_detection.dart';
import '../../../core/theme/app_theme.dart';

/// Subtly stacks secondary hazards (non-primary)
class SecondaryHazardsStack extends StatelessWidget {
  final List<HazardDetection> hazards;

  const SecondaryHazardsStack({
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
        return AppTheme.errorRed;
      case HazardType.vehicle:
        return AppTheme.warningOrange;
      case HazardType.obstacle:
        return AppTheme.warningOrange;
      case HazardType.animal:
        return Colors.brown;
      case HazardType.construction:
        return AppTheme.warningOrange;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (hazards.isEmpty) {
      return const SizedBox.shrink();
    }

    // Show max 3 secondary hazards, stacked with offset
    final displayHazards = hazards.take(3).toList();

    return Positioned(
      top: 100,
      left: AppTheme.spacingM,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: displayHazards.asMap().entries.map((entry) {
          final index = entry.key;
          final hazard = entry.value;
          return Container(
            margin: EdgeInsets.only(
              top: index * 8.0, // Subtle stacking offset
              left: index * 4.0,
            ),
            padding: const EdgeInsets.symmetric(
              horizontal: AppTheme.spacingM,
              vertical: AppTheme.spacingS,
            ),
            decoration: BoxDecoration(
              color: _getHazardColor(hazard.type).withOpacity(0.85),
              borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.2),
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
                  size: 16,
                ),
                const SizedBox(width: AppTheme.spacingXS),
                if (hazard.distance != null)
                  Text(
                    '${hazard.distance!.round()}m',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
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
