import 'dart:typed_data';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart' as http_parser;

import '../config/app_config.dart';
import '../models/hazard_detection.dart';

/// Hazard detection service that calls the FastAPI backend with camera frames.
///
/// The backend endpoint is expected at:
///   POST {AppConfig.backendBaseUrl}/detect-frame
/// with a multipart field named "file" containing a JPEG image.
class HazardDetectionService {
  final http.Client _client;

  HazardDetectionService({http.Client? client}) : _client = client ?? http.Client();

  Future<List<HazardDetection>> detectHazardsFromFrame(Uint8List jpegBytes) async {
    final uri = Uri.parse('${AppConfig.backendBaseUrl}/detect-frame');

    final request = http.MultipartRequest('POST', uri)
      ..files.add(
        http.MultipartFile.fromBytes(
          'file',
          jpegBytes,
          filename: 'frame.jpg',
          contentType: http_parser.MediaType('image', 'jpeg'),
        ),
      );

    final streamed = await _client.send(request);
    final response = await http.Response.fromStream(streamed);

    if (response.statusCode != 200) {
      // On any error, just return no hazards instead of crashing the UI
      print('Hazard backend error: ${response.statusCode} ${response.body}');
      return const [];
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final detections = data['detections'] as Map<String, dynamic>? ?? {};

    final road = (detections['road_damage'] as List<dynamic>? ?? const [])
        .cast<Map<String, dynamic>>();
    final general = (detections['general_objects'] as List<dynamic>? ?? const [])
        .cast<Map<String, dynamic>>();

    final hazards = <HazardDetection>[];

    void addHazardFromDetection(Map<String, dynamic> det, {required bool isRoad}) {
      final cls = (det['class'] as String?) ?? 'unknown';
      final confidence = (det['confidence'] as num?)?.toDouble() ?? 0.0;

      final type = _mapClassToHazardType(cls, isRoad: isRoad);
      final description = _buildDescription(cls, isRoad: isRoad);

      hazards.add(
        HazardDetection(
          id: '${isRoad ? 'road' : 'obj'}_${cls}_${hazards.length}',
          type: type,
          confidence: confidence,
          distance: null, // Distance estimation can be added later
          description: description,
        ),
      );
    }

    for (final det in road) {
      addHazardFromDetection(det, isRoad: true);
    }
    for (final det in general) {
      addHazardFromDetection(det, isRoad: false);
    }

    return hazards;
  }

  HazardType _mapClassToHazardType(String cls, {required bool isRoad}) {
    if (isRoad) {
      // Road damage is treated as obstacle/construction
      if (cls.toLowerCase().contains('work') || cls.toLowerCase().contains('construction')) {
        return HazardType.construction;
      }
      return HazardType.obstacle;
    }

    final c = cls.toLowerCase();
    if (c.contains('person') || c.contains('pedestrian')) {
      return HazardType.pedestrian;
    }
    if (c.contains('car') ||
        c.contains('bus') ||
        c.contains('truck') ||
        c.contains('motorcycle') ||
        c.contains('bicycle')) {
      return HazardType.vehicle;
    }
    if (c.contains('dog') || c.contains('cat') || c.contains('animal')) {
      return HazardType.animal;
    }

    return HazardType.obstacle;
  }

  String _buildDescription(String cls, {required bool isRoad}) {
    if (isRoad) {
      return 'Road damage: $cls';
    }
    return cls;
  }
}
