/// Perspektivische Abbildung zwischen zwei Vierecken.
library;

import 'dart:math';

typedef Pt = ({double x, double y});

/// Viereck in der Reihenfolge oben-links, oben-rechts, unten-rechts,
/// unten-links.
typedef Quad = List<Pt>;

/// 3x3-Homographie (h33 = 1), die Punkte der Ebene projektiv abbildet.
final class Homography {
  const Homography._(this._m);

  /// Bildet [src] eckenweise auf [dst] ab (je vier Punkte, s. [Quad]).
  /// Wirft [ArgumentError] bei entarteten Vierecken.
  factory Homography.fromQuads(Quad src, Quad dst) {
    if (src.length != 4 || dst.length != 4) {
      throw ArgumentError('Je vier Eckpunkte erwartet');
    }
    // Acht Gleichungen für h11..h32 (h33 = 1).
    final a = <List<double>>[];
    for (var i = 0; i < 4; i++) {
      final (x, y) = (src[i].x, src[i].y);
      final (u, v) = (dst[i].x, dst[i].y);
      a.add([x, y, 1, 0, 0, 0, -x * u, -y * u, u]);
      a.add([0, 0, 0, x, y, 1, -x * v, -y * v, v]);
    }
    return Homography._([..._solve(a), 1]);
  }

  final List<double> _m;

  Pt map(Pt p) {
    final m = _m;
    final w = m[6] * p.x + m[7] * p.y + m[8];
    return (
      x: (m[0] * p.x + m[1] * p.y + m[2]) / w,
      y: (m[3] * p.x + m[4] * p.y + m[5]) / w,
    );
  }
}

/// Gauß-Elimination mit Spaltenpivotsuche für ein n x (n+1)-System.
List<double> _solve(List<List<double>> a) {
  final n = a.length;
  final scale = a.expand((r) => r).fold(0.0, (m, v) => max(m, v.abs()));
  for (var col = 0; col < n; col++) {
    var pivot = col;
    for (var r = col + 1; r < n; r++) {
      if (a[r][col].abs() > a[pivot][col].abs()) pivot = r;
    }
    if (a[pivot][col].abs() <= 1e-9 * scale) {
      throw ArgumentError('Entartetes Viereck');
    }
    final tmp = a[col];
    a[col] = a[pivot];
    a[pivot] = tmp;
    for (var r = 0; r < n; r++) {
      if (r == col) continue;
      final f = a[r][col] / a[col][col];
      if (f == 0) continue;
      for (var k = col; k <= n; k++) {
        a[r][k] -= f * a[col][k];
      }
    }
  }
  return [for (var i = 0; i < n; i++) a[i][n] / a[i][i]];
}
