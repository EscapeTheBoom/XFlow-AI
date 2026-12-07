import 'package:flutter_test/flutter_test.dart';
import 'package:xflow_ai/src/vision/homography.dart';

Matcher near(Pt p, [double tol = 1e-6]) => isA<Pt>()
    .having((q) => q.x, 'x', closeTo(p.x, tol))
    .having((q) => q.y, 'y', closeTo(p.y, tol));

void main() {
  const unit = <Pt>[(x: 0, y: 0), (x: 1, y: 0), (x: 1, y: 1), (x: 0, y: 1)];
  const skewed = <Pt>[
    (x: 120, y: 80),
    (x: 470, y: 110),
    (x: 520, y: 600),
    (x: 60, y: 540),
  ];

  test('Identität bildet Punkte auf sich ab', () {
    final h = Homography.fromQuads(unit, unit);
    expect(h.map((x: 0.3, y: 0.7)), near((x: 0.3, y: 0.7)));
  });

  test('Ecken landen exakt auf den Zielecken', () {
    final h = Homography.fromQuads(unit, skewed);
    for (var i = 0; i < 4; i++) {
      expect(h.map(unit[i]), near(skewed[i]));
    }
  });

  test('Quadratmitte landet im Diagonalenschnitt (projektive Eigenschaft)', () {
    final h = Homography.fromQuads(unit, skewed);
    // Schnitt der Diagonalen p0-p2 und p1-p3, unabhängig berechnet.
    final (p0, p1, p2, p3) = (skewed[0], skewed[1], skewed[2], skewed[3]);
    final d1x = p2.x - p0.x, d1y = p2.y - p0.y;
    final d2x = p3.x - p1.x, d2y = p3.y - p1.y;
    final t =
        ((p1.x - p0.x) * d2y - (p1.y - p0.y) * d2x) / (d1x * d2y - d1y * d2x);
    expect(
      h.map((x: 0.5, y: 0.5)),
      near((x: p0.x + t * d1x, y: p0.y + t * d1y), 1e-6),
    );
  });

  test('Hin und zurück ergibt den Ausgangspunkt', () {
    final there = Homography.fromQuads(unit, skewed);
    final back = Homography.fromQuads(skewed, unit);
    const p = (x: 0.21, y: 0.83);
    expect(back.map(there.map(p)), near(p, 1e-9));
  });

  test('Entartetes Viereck wirft ArgumentError', () {
    const collapsed = <Pt>[
      (x: 0, y: 0),
      (x: 1, y: 0),
      (x: 2, y: 0),
      (x: 3, y: 0),
    ];
    expect(() => Homography.fromQuads(unit, collapsed), throwsArgumentError);
  });
}
