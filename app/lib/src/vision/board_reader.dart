import '../solver/solver.dart' show Grid, size;
import 'cell_classifier.dart';
import 'homography.dart';
import 'rgb_image.dart';

/// Arbeitsauflösung: längere Kante in Pixeln, auf die Fotos verkleinert werden.
const int workEdge = 1200;

/// Ergebnis der Bilderkennung.
final class BoardReading {
  const BoardReading({required this.cells, required this.corners});

  /// 4x4 Zellen, Zeile für Zeile von oben.
  final List<List<CellReading>> cells;

  /// Ecken der Spielfläche im Originalbild.
  final Quad corners;

  /// Vorgaben für den Solver (Farbindex oder `null` für leer).
  Grid toGrid() => [
    for (final row in cells) [for (final c in row) c.color?.index],
  ];

  /// Zellen, die der Nutzer bestätigen sollte.
  List<(int, int)> get uncertainCells => [
    for (var r = 0; r < size; r++)
      for (var c = 0; c < size; c++)
        if (cells[r][c].uncertain) (r, c),
  ];
}

/// Erkennt das Brett in [image]. `null`, wenn kein Spielfeld gefunden wurde.
BoardReading? readBoard(RgbImage image) {
  throw UnimplementedError('readBoard');
}
