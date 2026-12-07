import '../solver/solver.dart' show Grid, size;
import 'board_finder.dart';
import 'cell_classifier.dart';
import 'color.dart';
import 'homography.dart';
import 'rgb_image.dart';

/// Arbeitsauflösung: längere Kante in Pixeln, auf die Fotos verkleinert werden.
const int workEdge = 1200;

/// Ergebnis der Bilderkennung.
final class BoardReading {
  const BoardReading({
    required this.cells,
    required this.corners,
    required this.palette,
  });

  /// 4x4 Zellen, Zeile für Zeile von oben.
  final List<List<CellReading>> cells;

  /// Ecken der Spielfläche im Originalbild.
  final Quad corners;

  /// Die Steinfarben dieses Fotos (höchstens vier), sortiert nach Farbton.
  /// Index = Farbwert im Grid.
  final List<RgbColor> palette;

  /// Vorgaben für den Solver (Index in [palette] oder `null` für leer).
  Grid toGrid() => [
    for (final row in cells) [for (final c in row) c.color],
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
  final work = downscale(image, workEdge);
  final corners = findBoard(work);
  if (corners == null) return null;

  // Entzerrtes Spielfeld der Kantenlänge _warp; jede Zelle wird nur in ihren
  // inneren 50 % ausgewertet (Stege, Ränder und Restverzug bleiben außen vor).
  final toWork = Homography.fromQuads(const [
    (x: 0, y: 0),
    (x: _warp, y: 0),
    (x: _warp, y: _warp),
    (x: 0, y: _warp),
  ], corners);
  const step = _warp / size;
  // Pixel jeder Zelle einmal abtasten, dann zweimal klassifizieren: erst mit
  // den Standard-Farbtönen, dann mit den an die Aufnahme angepassten.
  final samples = [
    for (var r = 0; r < size; r++)
      [
        for (var c = 0; c < size; c++)
          [
            for (var y = ((r + .25) * step).ceil(); y < (r + .75) * step; y++)
              for (var x = ((c + .25) * step).ceil(); x < (c + .75) * step; x++)
                _hsvAt(work, toWork.map((x: x + .5, y: y + .5))),
          ],
      ],
  ];
  final first = [
    for (final row in samples) [for (final px in row) classifyCell(px)],
  ];
  // Die Steinfarben dieses Fotos: Gruppen der Farbtöne.
  final hues = groupHues([
    for (final row in first)
      for (final c in row)
        if (c.hue != null) c.hue!,
  ]);
  final cells = [
    for (final row in samples)
      [for (final px in row) classifyCell(px, hues: hues)],
  ];
  final palette = _palette(cells, hues.length);
  _markOutliers(cells);

  final sx = image.width / work.width, sy = image.height / work.height;
  return BoardReading(
    cells: cells,
    corners: [for (final p in corners) (x: p.x * sx, y: p.y * sy)],
    palette: palette,
  );
}

/// Kantenlänge des entzerrten Spielfelds in Abtastpunkten.
const double _warp = 400;

/// Ab so vielen Steinen einer Farbe ist ihr Median eine belastbare Referenz.
const int minPeersForOutlier = 3;

/// Relative Abweichung in Sättigung oder Helligkeit, ab der ein Stein auffällt.
const double outlierTolerance = 0.25;

Hsv _hsvAt(RgbImage img, Pt p) {
  final x = p.x.floor().clamp(0, img.width - 1);
  final y = p.y.floor().clamp(0, img.height - 1);
  final (r, g, b) = img.pixel(x, y);
  return rgbToHsv(r, g, b);
}

/// Gleiche Farbklasse, aber deutlich andere Sättigung/Helligkeit als die
/// übrigen (anderer Farbton eines Steins, Schatten) -> unsicher.
void _markOutliers(List<List<CellReading>> cells) {
  for (var color = 0; color < maxColors; color++) {
    final peers = [
      for (var r = 0; r < size; r++)
        for (var c = 0; c < size; c++)
          if (cells[r][c].color == color) (r, c),
    ];
    if (peers.length < minPeersForOutlier) continue;
    double median(int Function(CellReading) f) {
      final v = [for (final (r, c) in peers) f(cells[r][c])]..sort();
      final m = v.length ~/ 2;
      return v.length.isOdd ? v[m].toDouble() : (v[m - 1] + v[m]) / 2;
    }

    final ms = median((x) => x.saturation!), mv = median((x) => x.value!);
    for (final (r, c) in peers) {
      final cell = cells[r][c];
      if ((cell.saturation! - ms).abs() > outlierTolerance * ms ||
          (cell.value! - mv).abs() > outlierTolerance * mv) {
        cells[r][c] = cell.markOutlier();
      }
    }
  }
}

/// Anzeigefarbe je Gruppe: Median von Farbton, Sättigung und Helligkeit der
/// Steine dieser Gruppe.
List<RgbColor> _palette(List<List<CellReading>> cells, int count) => [
  for (var i = 0; i < count; i++)
    () {
      final members = [
        for (final row in cells)
          for (final c in row)
            if (c.color == i) c,
      ];
      if (members.isEmpty) return (255, 255, 255);
      double med(num Function(CellReading) f) {
        final v = [for (final c in members) f(c).toDouble()]..sort();
        final m = v.length ~/ 2;
        return v.length.isOdd ? v[m] : (v[m - 1] + v[m]) / 2;
      }

      final h = med((c) => c.hue!).round() % 180; // Dart: % ist nie negativ
      return hsvToRgb((
        h: h,
        s: med((c) => c.saturation!).round(),
        v: med((c) => c.value!).round(),
      ));
    }(),
];
