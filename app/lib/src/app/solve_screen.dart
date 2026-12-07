import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'analysis.dart';
import 'photo_camera.dart';

typedef Analyzer = Future<Analysis> Function(Uint8List photo);

/// Einziger Bildschirm: Vorschau, Auslöser, Lösung oder Fehler.
class SolveScreen extends StatefulWidget {
  const SolveScreen({super.key, required this.camera, required this.analyze});

  final PhotoCamera camera;
  final Analyzer analyze;

  @override
  State<SolveScreen> createState() => _SolveScreenState();
}

class _SolveScreenState extends State<SolveScreen> {
  @override
  Widget build(BuildContext context) {
    throw UnimplementedError('SolveScreen');
  }
}
