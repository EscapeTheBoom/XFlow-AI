import 'dart:math';
import 'dart:typed_data';

import 'homography.dart';
import 'rgb_image.dart';

/// Schwelle nach Otsu für Werte 0..255 (maximiert die Varianz zwischen den
/// Klassen). Pixel `> Schwelle` gehören zur hellen Klasse.
int otsuThreshold(List<int> histogram) {
  var total = 0;
  var sumAll = 0.0;
  for (var i = 0; i < histogram.length; i++) {
    total += histogram[i];
    sumAll += i * histogram[i];
  }
  var best = 0, bestVar = -1.0;
  var w0 = 0, sum0 = 0.0;
  for (var t = 0; t < histogram.length - 1; t++) {
    w0 += histogram[t];
    sum0 += t * histogram[t];
    final w1 = total - w0;
    if (w0 == 0 || w1 == 0) continue;
    final m0 = sum0 / w0, m1 = (sumAll - sum0) / w1;
    final between = w0 * w1 * (m0 - m1) * (m0 - m1);
    if (between > bestVar) {
      bestVar = between;
      best = t;
    }
  }
  return best;
}

/// Kantenlänge des Schließens (Lücken im hellen Rahmen, z. B. Kratzer, füllen).
const int closeKernel = 3;

/// Mindestfläche der Spielfläche relativ zum Bild.
const double minBoardArea = 0.03;

/// Sucht die Spielfläche und liefert ihre Ecken (oben-links, oben-rechts,
/// unten-rechts, unten-links) in Pixeln von [image], oder `null`, wenn kein
/// passendes Gebiet da ist.
///
/// Die Spielfläche ist das dunkle, zusammenhängende Raster aus Mulden und
/// Stegen, ringsum vom hellen Rahmen eingeschlossen. Die Farbe des Rahmens
/// spielt keine Rolle (silber, weiß, gelb …); Steine sind helle Inseln darin.
Quad? findBoard(RgbImage image) {
  final w = image.width, h = image.height, n = w * h;
  final val = Uint8List(n);
  final hist = List<int>.filled(256, 0);
  for (var i = 0, o = 0; i < n; i++, o += 3) {
    final v = max(image.data[o], max(image.data[o + 1], image.data[o + 2]));
    val[i] = v;
    hist[v]++;
  }
  // Helligkeitsschwelle per Otsu trennt hellen Rahmen (und Steine) von den
  // dunklen Mulden, unabhängig von der Belichtung. Große fremde Flächen (etwa
  // schwarze Balken) verschieben sie aber; deshalb auch etwas hellere und
  // dunklere Schwellen versuchen und das beste Gebiet nehmen.
  final otsu = otsuThreshold(hist);
  final thresholds = {
    for (final d in thresholdOffsets) (otsu + d).clamp(1, 254),
  };
  final labels = Int32List(n);
  Quad? best;
  var bestScore = 0.0;
  for (final vthr in thresholds) {
    var bright = Uint8List(n);
    for (var i = 0; i < n; i++) {
      if (val[i] > vthr) bright[i] = 1;
    }
    bright = _erode(_dilate(bright, w, h), w, h);
    labels.fillRange(0, n, -1);
    for (final c in _holes(bright, w, h, labels)) {
      if (c.area < minBoardArea * n) continue;
      final quad = c.corners;
      final quadArea = _shoelace(quad);
      if (quadArea <= 0) continue;
      final xs = quad.map((p) => p.x), ys = quad.map((p) => p.y);
      final bw = xs.reduce(max) - xs.reduce(min);
      final bh = ys.reduce(max) - ys.reduce(min);
      final aspect = min(bw, bh) / max(bw, bh);
      // Steine sind Inseln im dunklen Raster und zählen zur Fläche.
      final area = _filledArea(c, labels, w);
      final fill = area / quadArea;
      final score = area * aspect * min(fill, 1 / fill);
      if (aspect > 0.7 && fill > 0.8 && fill < 1.2 && score > bestScore) {
        best = quad;
        bestScore = score;
      }
    }
  }
  return best;
}

/// Abstände zur Otsu-Schwelle, die [findBoard] ausprobiert.
const List<int> thresholdOffsets = [0, 25, 50, -25];

/// Zusammenhängendes dunkles Gebiet, das den Bildrand nicht berührt.
final class _Hole {
  _Hole(this.id);
  final int id;
  int area = 0;
  int x0 = 1 << 30, y0 = 1 << 30, x1 = -1, y1 = -1;
  // Extrempunkte für die Ecken: min/max von x+y bzw. y-x.
  int minSum = 1 << 30, maxSum = -(1 << 30), minDiff = 1 << 30;
  int maxDiff = -(1 << 30);
  Pt tl = (x: 0, y: 0), br = (x: 0, y: 0), tr = (x: 0, y: 0);
  Pt bl = (x: 0, y: 0);

  void add(int x, int y) {
    area++;
    x0 = min(x0, x);
    y0 = min(y0, y);
    x1 = max(x1, x);
    y1 = max(y1, y);
    final s = x + y, d = y - x;
    final p = (x: x.toDouble(), y: y.toDouble());
    if (s < minSum) {
      minSum = s;
      tl = p;
    }
    if (s > maxSum) {
      maxSum = s;
      br = p;
    }
    if (d < minDiff) {
      minDiff = d;
      tr = p;
    }
    if (d > maxDiff) {
      maxDiff = d;
      bl = p;
    }
  }

  Quad get corners => [tl, tr, br, bl];
}

/// Dunkle Gebiete ohne Randkontakt: 4-zusammenhängende Pixel mit
/// `bright == 0`. [labels] erhält je Pixel die Nummer seines Gebiets.
List<_Hole> _holes(Uint8List bright, int w, int h, Int32List labels) {
  final queue = Int32List(w * h);
  final holes = <_Hole>[];
  var id = 0;
  for (var start = 0; start < w * h; start++) {
    if (bright[start] == 1 || labels[start] >= 0) continue;
    final hole = _Hole(id);
    var touchesBorder = false;
    var head = 0, tail = 0;
    queue[tail++] = start;
    labels[start] = id;
    while (head < tail) {
      final i = queue[head++];
      final x = i % w, y = i ~/ w;
      hole.add(x, y);
      if (x == 0 || y == 0 || x == w - 1 || y == h - 1) touchesBorder = true;
      void visit(int j) {
        if (bright[j] == 0 && labels[j] < 0) {
          labels[j] = id;
          queue[tail++] = j;
        }
      }

      if (x > 0) visit(i - 1);
      if (x < w - 1) visit(i + 1);
      if (y > 0) visit(i - w);
      if (y < h - 1) visit(i + w);
    }
    if (!touchesBorder) holes.add(hole);
    id++;
  }
  return holes;
}

/// Fläche von [hole] samt allen eingeschlossenen Inseln (Steine, Glanzlichter).
int _filledArea(_Hole hole, Int32List labels, int w) {
  // Von außen (Rand der erweiterten Bounding-Box) alles fluten, was nicht zum
  // Gebiet gehört; der Rest ist das gefüllte Gebiet.
  final x0 = hole.x0 - 1, y0 = hole.y0 - 1;
  final bw = hole.x1 - hole.x0 + 3, bh = hole.y1 - hole.y0 + 3;
  bool inHole(int bx, int by) {
    final x = x0 + bx, y = y0 + by;
    if (x < 0 || y < 0 || x >= w || y * w + x >= labels.length) return false;
    return labels[y * w + x] == hole.id;
  }

  final seen = Uint8List(bw * bh);
  final queue = Int32List(bw * bh);
  var head = 0, tail = 0;
  queue[tail++] = 0;
  seen[0] = 1;
  while (head < tail) {
    final i = queue[head++];
    final x = i % bw, y = i ~/ bw;
    void visit(int nx, int ny) {
      final j = ny * bw + nx;
      if (seen[j] == 0 && !inHole(nx, ny)) {
        seen[j] = 1;
        queue[tail++] = j;
      }
    }

    if (x > 0) visit(x - 1, y);
    if (x < bw - 1) visit(x + 1, y);
    if (y > 0) visit(x, y - 1);
    if (y < bh - 1) visit(x, y + 1);
  }
  return bw * bh - tail;
}

double _shoelace(Quad q) {
  var a = 0.0;
  for (var i = 0; i < q.length; i++) {
    final p = q[i], r = q[(i + 1) % q.length];
    a += p.x * r.y - r.x * p.y;
  }
  return a.abs() / 2;
}

/// Anzahl gesetzter Pixel je [closeKernel]-Fenster (über ein Summenbild).
Int32List _boxCount(Uint8List mask, int w, int h) {
  final sum = Int32List((w + 1) * (h + 1));
  for (var y = 0; y < h; y++) {
    var row = 0;
    for (var x = 0; x < w; x++) {
      row += mask[y * w + x];
      sum[(y + 1) * (w + 1) + x + 1] = sum[y * (w + 1) + x + 1] + row;
    }
  }
  const r = closeKernel ~/ 2;
  final out = Int32List(w * h);
  for (var y = 0; y < h; y++) {
    final y0 = max(0, y - r), y1 = min(h, y + r + 1);
    for (var x = 0; x < w; x++) {
      final x0 = max(0, x - r), x1 = min(w, x + r + 1);
      out[y * w + x] =
          sum[y1 * (w + 1) + x1] -
          sum[y0 * (w + 1) + x1] -
          sum[y1 * (w + 1) + x0] +
          sum[y0 * (w + 1) + x0];
    }
  }
  return out;
}

Uint8List _dilate(Uint8List mask, int w, int h) {
  final count = _boxCount(mask, w, h);
  return Uint8List.fromList([for (final c in count) c > 0 ? 1 : 0]);
}

Uint8List _erode(Uint8List mask, int w, int h) {
  // Am Bildrand zählt nur der sichtbare Teil des Fensters.
  final count = _boxCount(mask, w, h);
  final ones = _boxCount(Uint8List(w * h)..fillRange(0, w * h, 1), w, h);
  return Uint8List.fromList([
    for (var i = 0; i < w * h; i++) count[i] == ones[i] ? 1 : 0,
  ]);
}
