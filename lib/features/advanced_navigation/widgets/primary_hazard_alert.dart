import 'package:flutter/material.dart';
import '../../../core/models/hazard_detection.dart';
import '../../../core/theme/app_theme.dart';

/// Shows ONE primary hazard alert at a time (most critical/closest)
class PrimaryHazardAlert extends StatelessWidget {
  final HazardDetection hazard;

  const PrimaryHazardAlert({
    super.key,
    required this.hazard,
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

  String _getHazardLabel(HazardType type) {
    switch (type) {
      case HazardType.pedestrian:
        return 'PEDESTRIAN';
      case HazardType.vehicle:
        return 'VEHICLE';
      case HazardType.obstacle:
        return 'OBSTACLE';
      case HazardType.animal:
        return 'ANIMAL';
      case HazardType.construction:
        return 'CONSTRUCTION';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(AppTheme.spacingM),
      padding: const EdgeInsets.all(AppTheme.spacingM),
      decoration: BoxDecoration(
        color: _getHazardColor(hazard.type).withOpacity(0.95),
        borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(AppTheme.spacingS),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
            ),
            child: Icon(
              _getHazardIcon(hazard.type),
              color: Colors.white,
              size: 32,
            ),
          ),
          const SizedBox(width: AppTheme.spacingM),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _getHazardLabel(hazard.type),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.2,
                  ),
                ),
                if (hazard.distance != null) ...[
                  const SizedBox(height: AppTheme.spacingXS),
                  Text(
                    '${hazard.distance!.round()}m ahead',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
