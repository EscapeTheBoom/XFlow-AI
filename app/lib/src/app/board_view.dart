import 'package:flutter/material.dart';

import '../solver/solver.dart';
import '../vision/color.dart';

/// Anzeigefarbe einer Steinfarbe.
Color displayColor(StoneColor color) {
  throw UnimplementedError('displayColor');
}

/// Gelöstes 4x4-Brett. Vorgegebene Steine tragen eine Markierung.
class BoardView extends StatelessWidget {
  const BoardView({super.key, required this.given, required this.solution});

  final Grid given;
  final SolvedGrid solution;

  @override
  Widget build(BuildContext context) {
    throw UnimplementedError('BoardView');
  }
}
