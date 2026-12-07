/// Rendert synthetische Fotos eines X:Flow-Bretts für die Erkennungstests.
///
/// Bewusst unabhängig von der Produktions-Homographie: das Brett wird
/// *bilinear* auf ein beliebiges Viereck verzerrt (vorwärts, Punkt für Punkt
/// gesplattet). Das ist keine exakte Perspektive, weicht also absichtlich
/// leicht vom Modell der Erkennung ab.
library;

import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

import 'package:xflow_ai/src/vision/homography.dart';
import 'package:xflow_ai/src/vision/rgb_image.dart';

typedef Rgb = (int, int, int);

/// Steinfarben wie auf dem Referenzfoto (gerundet).
const Rgb red = (210, 25, 25);
const Rgb darkRed = (150, 45, 45);
const Rgb orange = (250, 140, 15);
const Rgb lime = (165, 225, 25);
const Rgb cyan = (40, 200, 230);

/// Blasses Grün: gleicher Farbton wie [lime], deutlich weniger Sättigung.
const Rgb paleLime = (170, 210, 90);

const Rgb silver = (185, 186, 190);

/// Gelber Kunststoffrahmen (zweite Brettvariante).
const Rgb yellowFrame = (235, 225, 110);
const Rgb _well = (25, 25, 28);
const Rgb _separator = (45, 45, 47);
const Rgb _relief = (62, 62, 64);
const Rgb _engraving = (40, 40, 42);
const Rgb _background = (60, 45, 35);
const Rgb _paper = (238, 238, 232);

/// Brettmaße in Brett-Einheiten (Breite 1).
const double boardW = 1.0;
const double boardH = 1.12;
const double wellX0 = 0.05, wellX1 = 0.95, wellY0 = 0.17, wellY1 = 1.07;
const double _gridMargin = 0.015;

/// Das Raster des Referenzfotos: R..L / L... / .LR. / ORLC
const List<List<Rgb?>> referenceLayout = [
  [darkRed, null, null, lime],
  [lime, null, null, null],
  [null, lime, red, null],
  [orange, red, lime, cyan],
];

/// Erwartetes Solver-Grid zu [referenceLayout] (0 Rot, 1 Orange, 2 Grün,
/// 3 Cyan).
const List<List<int?>> referenceGrid = [
  [0, null, null, 2],
  [2, null, null, null],
  [null, 2, 0, null],
  [1, 0, 2, 3],
];

/// Ein synthetisches Foto samt Sollwerten.
final class SyntheticPhoto {
  SyntheticPhoto(this.image, this.wellCorners);
  final RgbImage image;

  /// Wahre Ecken der Spielfläche (Mulde) im Bild.
  final Quad wellCorners;
}

/// Rendert ein Foto.
///
/// [frame] sind die Bildpositionen der äußeren Rahmenecken (oben-links,
/// oben-rechts, unten-rechts, unten-links). [noise] addiert gleichverteiltes
/// Rauschen ±noise je Kanal, [lightFrom]..[lightTo] ist ein horizontaler
/// Helligkeitsverlauf. [withBoard] = false rendert nur den Hintergrund.
SyntheticPhoto renderPhoto({
  int width = 600,
  int height = 800,
  Quad? frame,
  List<List<Rgb?>> layout = referenceLayout,
  int noise = 0,
  double lightFrom = 1,
  double lightTo = 1,
  bool withBoard = true,
  Rgb frameColor = silver,
  int seed = 1,
}) {
  final img = RgbImage.blank(width, height);
  final q =
      frame ??
      [
        (x: 0.15 * width, y: 0.2 * height),
        (x: 0.85 * width, y: 0.2 * height),
        (x: 0.85 * width, y: 0.2 * height + 0.7 * width * boardH),
        (x: 0.15 * width, y: 0.2 * height + 0.7 * width * boardH),
      ];

  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final paper = x < 0.12 * width && y < 0.15 * height;
      final (r, g, b) = paper ? _paper : _background;
      img.setPixel(x, y, r, g, b);
    }
  }

  Pt toImage(double u, double v) {
    final s = u / boardW, t = v / boardH;
    double lerp(double Function(Pt) f) =>
        (1 - s) * (1 - t) * f(q[0]) +
        s * (1 - t) * f(q[1]) +
        s * t * f(q[2]) +
        (1 - s) * t * f(q[3]);
    return (x: lerp((p) => p.x), y: lerp((p) => p.y));
  }

  if (withBoard) {
    // Dicht genug abtasten, dass jedes Bildpixel mindestens einen Treffer hat.
    double dist(Pt a, Pt b) => sqrt(pow(a.x - b.x, 2) + pow(a.y - b.y, 2));
    final longest = [
      dist(q[0], q[1]),
      dist(q[1], q[2]),
      dist(q[2], q[3]),
      dist(q[3], q[0]),
    ].reduce(max);
    final steps = (longest * 2.5).ceil();
    for (var j = 0; j <= steps; j++) {
      for (var i = 0; i <= steps; i++) {
        final u = boardW * i / steps, v = boardH * j / steps;
        final p = toImage(u, v);
        final x = p.x.round(), y = p.y.round();
        if (x < 0 || y < 0 || x >= width || y >= height) continue;
        final (r, g, b) = _boardColor(u, v, layout, frameColor);
        img.setPixel(x, y, r, g, b);
      }
    }
  }

  final rng = Random(seed);
  for (var y = 0; y < height; y++) {
    final light = lightFrom + (lightTo - lightFrom) * y / (height - 1);
    for (var x = 0; x < width; x++) {
      final o = img.offset(x, y);
      for (var k = 0; k < 3; k++) {
        final n = noise == 0 ? 0 : rng.nextInt(2 * noise + 1) - noise;
        img.data[o + k] = (img.data[o + k] * light + n).round().clamp(0, 255);
      }
    }
  }

  return SyntheticPhoto(img, [
    toImage(wellX0, wellY0),
    toImage(wellX1, wellY0),
    toImage(wellX1, wellY1),
    toImage(wellX0, wellY1),
  ]);
}

Rgb _boardColor(double u, double v, List<List<Rgb?>> layout, Rgb frame) {
  final inWell = u >= wellX0 && u <= wellX1 && v >= wellY0 && v <= wellY1;
  if (!inWell) {
    // Gravur im Kopfbereich („X:FLOW  x-flow.info“) als dunkle Balken.
    final engraved =
        v > 0.04 &&
        v < 0.11 &&
        ((u > 0.08 && u < 0.32) || (u > 0.5 && u < 0.92)) &&
        ((u * 40).floor() % 3 != 0);
    return engraved ? _engraving : frame;
  }
  final gx0 = wellX0 + _gridMargin, gy0 = wellY0 + _gridMargin;
  final cell = (wellX1 - wellX0 - 2 * _gridMargin) / 4;
  final fx = (u - gx0) / cell, fy = (v - gy0) / cell;
  if (fx < 0 || fy < 0 || fx >= 4 || fy >= 4) return _well;
  final c = fx.floor(), r = fy.floor();
  final lx = fx - c, ly = fy - r; // Lage in der Zelle 0..1
  if (lx < 0.02 || lx > 0.98 || ly < 0.02 || ly > 0.98) return _separator;
  final stone = layout[r][c];
  if (stone != null) {
    final inStone = lx > 0.06 && lx < 0.94 && ly > 0.06 && ly < 0.94;
    return inStone ? stone : _well;
  }
  // Fünfeck-Relief in der Zellmitte (als Ring angenähert).
  final d = sqrt(pow(lx - 0.5, 2) + pow(ly - 0.5, 2));
  return (d > 0.08 && d < 0.11) ? _relief : _well;
}

/// Alle vier Ecken liegen höchstens [tolFraction] der Brettbreite neben dem Soll.
void expectCorners(Quad? found, Quad expected, {double tolFraction = 0.02}) {
  expect(found, isNotNull, reason: 'kein Brett gefunden');
  final w = sqrt(
    pow(expected[1].x - expected[0].x, 2) +
        pow(expected[1].y - expected[0].y, 2),
  );
  for (var i = 0; i < 4; i++) {
    final d = sqrt(
      pow(found![i].x - expected[i].x, 2) + pow(found[i].y - expected[i].y, 2),
    );
    expect(
      d,
      lessThan(tolFraction * w),
      reason: 'Ecke $i: $found vs $expected',
    );
  }
}
