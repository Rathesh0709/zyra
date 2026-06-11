import 'dart:ui' as ui;
import 'package:flutter/material.dart' show Colors, FontWeight, TextPainter, TextSpan, TextStyle;
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';

/// Helper to create simple blue circle markers for speed cameras.
/// Used in list / management screens where we don't need the speed limit label.
Future<BitmapDescriptor> createBlueCircleMarker() async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  const size = 50.0;
  const radius = size / 2;

  // Draw blue circle
  final paint = ui.Paint()
    ..color = Colors.blue
    ..style = ui.PaintingStyle.fill;

  canvas.drawCircle(const ui.Offset(radius, radius), radius - 2, paint);

  // Draw white border
  final borderPaint = ui.Paint()
    ..color = Colors.white
    ..style = ui.PaintingStyle.stroke
    ..strokeWidth = 3;

  canvas.drawCircle(const ui.Offset(radius, radius), radius - 2, borderPaint);

  // Draw camera icon in center
  final iconPaint = ui.Paint()
    ..color = Colors.white
    ..style = ui.PaintingStyle.fill;

  canvas.drawRRect(
    ui.RRect.fromRectAndRadius(
      const ui.Rect.fromLTWH(radius - 8, radius - 6, 16, 12),
      const ui.Radius.circular(2),
    ),
    iconPaint,
  );
  canvas.drawCircle(const ui.Offset(radius, radius - 2), 3, iconPaint);

  final picture = recorder.endRecording();
  final image = await picture.toImage(size.toInt(), size.toInt());
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);

  return BitmapDescriptor.fromBytes(bytes!.buffer.asUint8List());
}

/// Helper to create a camera marker that also displays the speed limit above it.
/// This is used on the navigation map so users can see the limit directly on the marker.
Future<BitmapDescriptor> createCameraLimitMarker(int speedLimitKmh) async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  const width = 90.0;
  const height = 110.0;

  // --- Draw speed limit sign at the top ---
  const signCenter = ui.Offset(width / 2, 30);
  const signRadius = 24.0;

  // White circle
  final whitePaint = ui.Paint()
    ..color = Colors.white
    ..style = ui.PaintingStyle.fill;
  canvas.drawCircle(signCenter, signRadius, whitePaint);

  // Red border
  final redBorder = ui.Paint()
    ..color = const ui.Color(0xFFE01E1E)
    ..style = ui.PaintingStyle.stroke
    ..strokeWidth = 4;
  canvas.drawCircle(signCenter, signRadius, redBorder);

  // Speed text
  final textPainter = TextPainter(
    text: TextSpan(
      text: speedLimitKmh.toString(),
      style: const TextStyle(
        color: Colors.black,
        fontSize: 18,
        fontWeight: FontWeight.w700,
      ),
    ),
    textDirection: ui.TextDirection.ltr,
  )..layout();

  final textOffset = signCenter -
      ui.Offset(textPainter.width / 2, textPainter.height / 2);
  textPainter.paint(canvas, textOffset);

  // --- Draw blue camera marker below ---
  const markerCenter = ui.Offset(width / 2, 80);
  const markerRadius = 18.0;

  final bluePaint = ui.Paint()
    ..color = const ui.Color(0xFF0D59F2)
    ..style = ui.PaintingStyle.fill;
  canvas.drawCircle(markerCenter, markerRadius, bluePaint);

  final blueBorder = ui.Paint()
    ..color = Colors.white
    ..style = ui.PaintingStyle.stroke
    ..strokeWidth = 2;
  canvas.drawCircle(markerCenter, markerRadius, blueBorder);

  // Simple white camera glyph
  final cameraPaint = ui.Paint()
    ..color = Colors.white
    ..style = ui.PaintingStyle.fill;
  canvas.drawRRect(
    ui.RRect.fromRectAndRadius(
      ui.Rect.fromCenter(center: markerCenter, width: 20, height: 12),
      const ui.Radius.circular(3),
    ),
    cameraPaint,
  );
  canvas.drawCircle(
    markerCenter.translate(0, -2),
    3,
    cameraPaint,
  );

  final picture = recorder.endRecording();
  final image = await picture.toImage(width.toInt(), height.toInt());
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);

  return BitmapDescriptor.fromBytes(bytes!.buffer.asUint8List());
}

/// Check if a point (camera location) is near any point on a route polyline.
/// Returns true if the point is within bufferMeters of any segment of the route.
bool isPointNearRoute({
  required double pointLat,
  required double pointLon,
  required List<LatLng> routePoints,
  double bufferMeters = 100.0,
}) {
  if (routePoints.isEmpty) return false;
  
  // Check distance to each segment of the route
  for (int i = 0; i < routePoints.length - 1; i++) {
    final segmentStart = routePoints[i];
    final segmentEnd = routePoints[i + 1];
    
    // Calculate distance from point to line segment
    final distance = _distanceToLineSegment(
      pointLat,
      pointLon,
      segmentStart.latitude,
      segmentStart.longitude,
      segmentEnd.latitude,
      segmentEnd.longitude,
    );
    
    if (distance <= bufferMeters) {
      return true;
    }
  }
  
  return false;
}

/// Calculate the shortest distance from a point to a line segment.
double _distanceToLineSegment(
  double pointLat,
  double pointLon,
  double lineStartLat,
  double lineStartLon,
  double lineEndLat,
  double lineEndLon,
) {
  // Convert to meters for calculation
  final A = pointLat - lineStartLat;
  final B = pointLon - lineStartLon;
  final C = lineEndLat - lineStartLat;
  final D = lineEndLon - lineStartLon;
  
  final dot = A * C + B * D;
  final lenSq = C * C + D * D;
  
  if (lenSq == 0) {
    // Line segment is a point, return distance to that point
    return Geolocator.distanceBetween(
      pointLat,
      pointLon,
      lineStartLat,
      lineStartLon,
    );
  }
  
  final param = dot / lenSq;
  
  double closestLat, closestLon;
  
  if (param < 0) {
    closestLat = lineStartLat;
    closestLon = lineStartLon;
  } else if (param > 1) {
    closestLat = lineEndLat;
    closestLon = lineEndLon;
  } else {
    closestLat = lineStartLat + param * C;
    closestLon = lineStartLon + param * D;
  }
  
  return Geolocator.distanceBetween(
    pointLat,
    pointLon,
    closestLat,
    closestLon,
  );
}
