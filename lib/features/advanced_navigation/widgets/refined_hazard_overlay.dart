import 'package:flutter/material.dart';
import '../../../core/models/hazard_detection.dart';
import '../../../core/theme/app_theme.dart';

/// Refined hazard overlay showing ONE primary hazard prominently
/// Secondary hazards are stacked subtly below
class RefinedHazardOverlay extends StatelessWidget {
  final List<HazardDetection> hazards;

  const RefinedHazardOverlay({
    super.key,
    required this.hazards,
  });

  @override
  Widget build(BuildContext context) {
    if (hazards.isEmpty) {
      return const SizedBox.shrink();
    }

    // Sort by confidence and distance - most critical first
    final sortedHazards = List<HazardDetection>.from(hazards)
      ..sort((a, b) {
        // Prioritize by confidence first, then distance
        final confidenceDiff = b.confidence.compareTo(a.confidence);
        if (confidenceDiff != 0) return confidenceDiff;
        if (a.distance == null) return 1;
        if (b.distance == null) return -1;
        return a.distance!.compareTo(b.distance!);
      });

    final primaryHazard = sortedHazards.first;
    final secondaryHazards = sortedHazards.length > 1
        ? sortedHazards.sublist(1, sortedHazards.length > 4 ? 4 : sortedHazards.length)
        : <HazardDetection>[];

    return Container(
      constraints: const BoxConstraints(maxWidth: 280),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Primary hazard - prominent
          _PrimaryHazardCard(hazard: primaryHazard),
          if (secondaryHazards.isNotEmpty) ...[
            const SizedBox(height: AppTheme.spacingS),
            // Secondary hazards - subtle stack
            ...secondaryHazards.map((hazard) => Padding(
                  padding: const EdgeInsets.only(bottom: AppTheme.spacingXS),
                  child: _SecondaryHazardCard(hazard: hazard),
                )),
          ],
        ],
      ),
    );
  }
}

class _PrimaryHazardCard extends StatelessWidget {
  final HazardDetection hazard;

  const _PrimaryHazardCard({required this.hazard});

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
        return Colors.amber;
      case HazardType.animal:
        return Colors.brown;
      case HazardType.construction:
        return AppTheme.warningOrange;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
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
        border: Border.all(
          color: Colors.white.withOpacity(0.3),
          width: 2,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            _getHazardIcon(hazard.type),
            color: Colors.white,
            size: 32,
          ),
          const SizedBox(width: AppTheme.spacingM),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  hazard.description ?? hazard.type.name.toUpperCase(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.5,
                  ),
                ),
                if (hazard.distance != null) ...[
                  const SizedBox(height: AppTheme.spacingXS),
                  Row(
                    children: [
                      const Icon(
                        Icons.straighten,
                        color: Colors.white,
                        size: 14,
                      ),
                      const SizedBox(width: AppTheme.spacingXS),
                      Text(
                        '${hazard.distance!.round()}m',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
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

class _SecondaryHazardCard extends StatelessWidget {
  final HazardDetection hazard;

  const _SecondaryHazardCard({required this.hazard});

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
        return Colors.amber;
      case HazardType.animal:
        return Colors.brown;
      case HazardType.construction:
        return AppTheme.warningOrange;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTheme.spacingM,
        vertical: AppTheme.spacingS,
      ),
      decoration: BoxDecoration(
        color: _getHazardColor(hazard.type).withOpacity(0.7),
        borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
        border: Border.all(
          color: Colors.white.withOpacity(0.2),
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            _getHazardIcon(hazard.type),
            color: Colors.white,
            size: 18,
          ),
          const SizedBox(width: AppTheme.spacingS),
          Flexible(
            child: Text(
              hazard.description ?? hazard.type.name,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (hazard.distance != null) ...[
            const SizedBox(width: AppTheme.spacingXS),
            Text(
              '${hazard.distance!.round()}m',
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 11,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
