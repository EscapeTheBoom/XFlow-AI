/// Perspektivische Abbildung zwischen zwei Vierecken.
library;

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
    throw UnimplementedError('Homography.fromQuads');
  }

  final List<double> _m;

  Pt map(Pt p) {
    throw UnimplementedError('Homography.map');
  }
}
