import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:flutter/scheduler.dart';

/// Thin wrapper around [CameraPreview] that also exposes a per-frame callback
/// tick to allow the parent to decide when to capture/send frames to backend.
class CameraPreviewWidget extends StatefulWidget {
  final CameraController controller;
  final Future<void> Function()? onFrameTick;

  const CameraPreviewWidget({
    super.key,
    required this.controller,
    this.onFrameTick,
  });

  @override
  State<CameraPreviewWidget> createState() => _CameraPreviewWidgetState();
}

class _CameraPreviewWidgetState extends State<CameraPreviewWidget>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((_) async {
      if (widget.onFrameTick != null) {
        await widget.onFrameTick!();
      }
    });
    _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.controller.value.isInitialized) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    return SizedBox.expand(
      child: CameraPreview(widget.controller),
    );
  }
}
