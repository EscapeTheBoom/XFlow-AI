import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/widgets.dart';

import 'photo_camera.dart';

/// [PhotoCamera] mit dem `camera`-Plugin (Rückkamera, ohne Ton).
///
/// Einzige Datei, die das Plugin importiert; Tests verwenden eine Attrappe.
final class DeviceCamera implements PhotoCamera {
  CameraController? _controller;

  @override
  Future<void> start() async {
    final List<CameraDescription> cameras;
    try {
      cameras = await availableCameras();
    } on CameraException catch (e) {
      throw CameraStartException(denied: _isDenied(e), detail: e.code);
    }
    if (cameras.isEmpty) {
      throw const CameraStartException(denied: false, detail: 'keine Kamera');
    }
    final back = cameras.firstWhere(
      (c) => c.lensDirection == CameraLensDirection.back,
      orElse: () => cameras.first,
    );
    final controller = CameraController(
      back,
      ResolutionPreset.high,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.jpeg,
    );
    try {
      await controller.initialize();
    } on CameraException catch (e) {
      await controller.dispose();
      throw CameraStartException(denied: _isDenied(e), detail: e.code);
    }
    _controller = controller;
  }

  static bool _isDenied(CameraException e) =>
      e.code.startsWith('CameraAccessDenied') ||
      e.code == 'CameraAccessRestricted';

  @override
  Widget preview() {
    final controller = _controller!;
    // Im Browser füllt das Video-Element seine Box schon selbst (object-fit:
    // cover); nativ liefert das Plugin die Größe im Querformat.
    if (kIsWeb) return SizedBox.expand(child: controller.buildPreview());
    final size = controller.value.previewSize;
    if (size == null) return const SizedBox.expand();
    return SizedBox.expand(
      child: FittedBox(
        fit: BoxFit.cover,
        clipBehavior: Clip.hardEdge,
        child: SizedBox(
          width: size.shortestSide,
          height: size.longestSide,
          child: controller.buildPreview(),
        ),
      ),
    );
  }

  @override
  Future<Uint8List> capture() async {
    final file = await _controller!.takePicture();
    return file.readAsBytes();
  }

  @override
  Future<void> dispose() async {
    await _controller?.dispose();
    _controller = null;
  }
}
