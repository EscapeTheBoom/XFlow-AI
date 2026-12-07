import 'package:flutter/material.dart';

import '../solver/solver.dart' show Grid, SolvedGrid, size;
import '../vision/color.dart' show RgbColor;

/// Gelöstes 4x4-Brett. Vorgegebene Steine tragen einen Punkt; Felder einer
/// unbekannten Farbe sind weiß mit grauem Fragezeichen.
class BoardView extends StatelessWidget {
  const BoardView({
    super.key,
    required this.given,
    required this.solution,
    required this.colors,
  });

  final Grid given;
  final SolvedGrid solution;

  /// Anzeigefarbe je Farbwert; `null` = unbekannt.
  final List<RgbColor?> colors;

  static const double _gap = 6;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final side = constraints.biggest.shortestSide;
          if (side <= 0) return const SizedBox.shrink();
          final cell = (side - _gap * (size - 1)) / size;
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var r = 0; r < size; r++) ...[
                if (r > 0) const SizedBox(height: _gap),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var c = 0; c < size; c++) ...[
                      if (c > 0) const SizedBox(width: _gap),
                      _cell(r, c, cell),
                    ],
                  ],
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _cell(int r, int c, double side) {
    final value = solution[r][c];
    final rgb = value < colors.length ? colors[value] : null;
    return Container(
      key: Key('cell-$r-$c'),
      width: side,
      height: side,
      decoration: BoxDecoration(
        color: rgb == null
            ? Colors.white
            : Color.fromARGB(255, rgb.$1, rgb.$2, rgb.$3),
        borderRadius: BorderRadius.circular(side * 0.18),
      ),
      alignment: Alignment.center,
      child: rgb == null
          ? Text(
              '?',
              key: Key('unknown-$r-$c'),
              style: TextStyle(
                color: Colors.grey,
                fontSize: side * 0.5,
                fontWeight: FontWeight.bold,
              ),
            )
          : given[r][c] == null
          ? null
          : Container(
              key: Key('given-$r-$c'),
              width: side * 0.22,
              height: side * 0.22,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
            ),
    );
  }
}
