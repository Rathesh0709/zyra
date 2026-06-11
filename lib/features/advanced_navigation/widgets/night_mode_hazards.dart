import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';

/// DB-based hazard placeholders for night mode (mocked)
class NightModeHazards extends StatelessWidget {
  const NightModeHazards({super.key});

  @override
  Widget build(BuildContext context) {
    // Mock DB-based hazards for night mode
    final mockHazards = [
      {'type': 'Speed Bump', 'distance': '50m'},
      {'type': 'Sharp Turn', 'distance': '200m'},
      {'type': 'School Zone', 'distance': '150m'},
    ];

    return Positioned(
      top: AppTheme.spacingXL,
      left: AppTheme.spacingM,
      right: AppTheme.spacingM,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: mockHazards.map((hazard) {
          return Container(
            margin: const EdgeInsets.only(bottom: AppTheme.spacingM),
            padding: const EdgeInsets.all(AppTheme.spacingM),
            decoration: BoxDecoration(
              color: AppTheme.nightSurface,
              borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
              border: Border.all(
                color: AppTheme.nightAccent.withOpacity(0.3),
                width: 1,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.warning_amber_rounded,
                  color: AppTheme.nightAccent,
                  size: 24,
                ),
                const SizedBox(width: AppTheme.spacingM),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        hazard['type']!,
                        style: TextStyle(
                          color: AppTheme.nightTextPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: AppTheme.spacingXS),
                      Text(
                        '${hazard['distance']} ahead',
                        style: TextStyle(
                          color: AppTheme.nightTextSecondary,
                          fontSize: 14,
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
