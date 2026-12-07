import 'dart:typed_data';

import 'package:flutter/widgets.dart';

/// Kamera, wie der Aufnahme-Bildschirm sie braucht. Die echte Umsetzung
/// steckt in `device_camera.dart` (einzige Datei mit dem Kamera-Plugin);
/// Tests verwenden eine Attrappe.
abstract interface class PhotoCamera {
  /// Startet die Kamera. Wirft [CameraStartException], wenn das nicht geht.
  Future<void> start();

  /// Live-Vorschau; erst nach erfolgreichem [start] aufrufen.
  Widget preview();

  /// Nimmt ein Foto auf und liefert die Bilddaten (JPEG).
  Future<Uint8List> capture();

  Future<void> dispose();
}

/// Kamera konnte nicht gestartet werden.
final class CameraStartException implements Exception {
  const CameraStartException({required this.denied, this.detail});

  /// Der Nutzer hat den Kamerazugriff verweigert.
  final bool denied;
  final String? detail;

  @override
  String toString() => 'CameraStartException(denied: $denied, $detail)';
}
