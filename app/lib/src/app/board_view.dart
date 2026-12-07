import 'package:flutter/material.dart';

import '../solver/solver.dart' show Grid, SolvedGrid, size;
import '../vision/color.dart';

/// Anzeigefarbe einer Steinfarbe (angelehnt an die echten Steine).
Color displayColor(StoneColor color) => switch (color) {
  StoneColor.red => const Color(0xFFD21919),
  StoneColor.orange => const Color(0xFFFA8C0F),
  StoneColor.lime => const Color(0xFFA5E119),
  StoneColor.cyan => const Color(0xFF28C8E6),
};

/// Gelöstes 4x4-Brett. Vorgegebene Steine tragen einen Punkt.
class BoardView extends StatelessWidget {
  const BoardView({super.key, required this.given, required this.solution});

  final Grid given;
  final SolvedGrid solution;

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

  Widget _cell(int r, int c, double side) => Container(
    key: Key('cell-$r-$c'),
    width: side,
    height: side,
    decoration: BoxDecoration(
      color: displayColor(StoneColor.values[solution[r][c]]),
      borderRadius: BorderRadius.circular(side * 0.18),
    ),
    alignment: Alignment.center,
    child: given[r][c] == null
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
