import 'dart:math';
import 'dart:typed_data';

import 'color.dart';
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

/// Unter dieser Sättigung ist ein Pixel unbunt (Silber, Schwarz, Papier).
const int achromaticSaturation = 50;

/// Kantenlänge des Schließens (Lücken im Silber, z. B. Kratzer, füllen).
const int closeKernel = 7;

/// Mindestfläche der Spielfläche relativ zum Bild.
const double minBoardArea = 0.03;

/// Sucht die Spielfläche als Loch im silbernen Rahmen und liefert ihre Ecken
/// (oben-links, oben-rechts, unten-rechts, unten-links) in Pixeln von
/// [image], oder `null`, wenn kein passendes Loch da ist.
Quad? findBoard(RgbImage image) {
  final w = image.width, h = image.height, n = w * h;
  final sat = Uint8List(n), val = Uint8List(n);
  final hist = List<int>.filled(256, 0);
  for (var i = 0, o = 0; i < n; i++, o += 3) {
    final hsv = rgbToHsv(image.data[o], image.data[o + 1], image.data[o + 2]);
    sat[i] = hsv.s;
    val[i] = hsv.v;
    if (hsv.s < achromaticSaturation) hist[hsv.v]++;
  }
  // Helligkeitsschwelle per Otsu über die unbunten Pixel: trennt silbernen
  // Rahmen von schwarzen Mulden, unabhängig von der Belichtung.
  final vthr = otsuThreshold(hist);
  var silver = Uint8List(n);
  for (var i = 0; i < n; i++) {
    if (sat[i] < achromaticSaturation && val[i] > vthr) silver[i] = 1;
  }
  silver = _erode(_dilate(silver, w, h), w, h);

  Quad? best;
  var bestScore = 0.0;
  for (final c in _holes(silver, w, h)) {
    if (c.area < minBoardArea * n) continue;
    final quad = c.corners;
    final quadArea = _shoelace(quad);
    if (quadArea <= 0) continue;
    final xs = quad.map((p) => p.x), ys = quad.map((p) => p.y);
    final bw = xs.reduce(max) - xs.reduce(min);
    final bh = ys.reduce(max) - ys.reduce(min);
    final aspect = min(bw, bh) / max(bw, bh);
    final fill = c.area / quadArea;
    final score = c.area * aspect * min(fill, 1);
    if (aspect > 0.7 && fill > 0.8 && score > bestScore) {
      best = quad;
      bestScore = score;
    }
  }
  return best;
}

/// Zusammenhängendes Gebiet ohne Silber, das den Bildrand nicht berührt.
final class _Hole {
  int area = 0;
  // Extrempunkte für die Ecken: min/max von x+y bzw. y-x.
  int minSum = 1 << 30, maxSum = -(1 << 30), minDiff = 1 << 30;
  int maxDiff = -(1 << 30);
  Pt tl = (x: 0, y: 0), br = (x: 0, y: 0), tr = (x: 0, y: 0);
  Pt bl = (x: 0, y: 0);

  void add(int x, int y) {
    area++;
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

/// Löcher im Silber: 4-zusammenhängende Nicht-Silber-Gebiete ohne Randkontakt.
List<_Hole> _holes(Uint8List silver, int w, int h) {
  final seen = Uint8List(w * h);
  final queue = Int32List(w * h);
  final holes = <_Hole>[];
  for (var start = 0; start < w * h; start++) {
    if (silver[start] == 1 || seen[start] == 1) continue;
    final hole = _Hole();
    var touchesBorder = false;
    var head = 0, tail = 0;
    queue[tail++] = start;
    seen[start] = 1;
    while (head < tail) {
      final i = queue[head++];
      final x = i % w, y = i ~/ w;
      hole.add(x, y);
      if (x == 0 || y == 0 || x == w - 1 || y == h - 1) touchesBorder = true;
      void visit(int j) {
        if (silver[j] == 0 && seen[j] == 0) {
          seen[j] = 1;
          queue[tail++] = j;
        }
      }

      if (x > 0) visit(i - 1);
      if (x < w - 1) visit(i + 1);
      if (y > 0) visit(i - w);
      if (y < h - 1) visit(i + w);
    }
    if (!touchesBorder) holes.add(hole);
  }
  return holes;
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
