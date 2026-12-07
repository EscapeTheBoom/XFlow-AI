import 'package:flutter_test/flutter_test.dart';
import 'package:xflow_ai/src/vision/cell_classifier.dart';
import 'package:xflow_ai/src/vision/color.dart';

/// [n] Pixel, davon Anteil [colored] mit Farbton [hue], Rest schwarze Mulde.
List<Hsv> pixels({
  required int hue,
  double colored = 1,
  int n = 200,
  int s = 200,
  int v = 200,
}) {
  final k = (n * colored).round();
  return [
    for (var i = 0; i < k; i++) (h: hue, s: s, v: v),
    for (var i = k; i < n; i++) (h: 0, s: 5, v: 30),
  ];
}

void main() {
  for (final color in StoneColor.values) {
    test('Prototyp-Farbton ${color.name} wird sicher erkannt', () {
      final r = classifyCell(pixels(hue: color.hue));
      expect(r.color, color.index);
      expect(r.confidence, greaterThan(0.9));
      expect(r.uncertain, isFalse);
    });
  }

  test('Dunkelrot jenseits von 0 (Hue 178) zählt als Rot', () {
    final r = classifyCell(pixels(hue: 178, s: 170, v: 150));
    expect(r.color, StoneColor.red.index);
    expect(r.uncertain, isFalse);
  });

  test('schwarze Mulde ist leer und sicher', () {
    final r = classifyCell(pixels(hue: 0, colored: 0));
    expect(r.isEmpty, isTrue);
    expect(r.uncertain, isFalse);
  });

  test('graues Fünfeck-Relief macht eine Zelle nicht farbig', () {
    final relief = [
      for (var i = 0; i < 40; i++) (h: 100, s: 20, v: 80),
      for (var i = 0; i < 160; i++) (h: 0, s: 5, v: 30),
    ];
    final r = classifyCell(relief);
    expect(r.isEmpty, isTrue);
    expect(r.uncertain, isFalse);
  });

  test('blasser, überbelichteter Stein (Webcam) zählt als farbig', () {
    final r = classifyCell(pixels(hue: 30, s: 75, v: 255));
    expect(r.isEmpty, isFalse);
  });

  test('dunkle Mulde mit Farbstich bleibt leer', () {
    final tinted = [
      for (var i = 0; i < 100; i++) (h: 33, s: 107, v: 54),
      for (var i = 0; i < 100; i++) (h: 33, s: 57, v: 100),
    ];
    expect(classifyCell(tinted).isEmpty, isTrue);
  });

  test(
    'eigene Farbtöne: Hue 30 ist Gruppe 1, wenn die Gruppen bei 7/30/41 liegen',
    () {
      final r = classifyCell(pixels(hue: 30), hues: const [7, 30, 41]);
      expect(r.color, 1);
      expect(r.uncertain, isFalse);
    },
  );

  test('nur eine Farbgruppe: sicher, wenn der Farbton passt', () {
    final r = classifyCell(pixels(hue: 120), hues: const [120]);
    expect(r.color, 0);
    expect(r.uncertain, isFalse);
  });

  group('groupHues', () {
    test('Standardsteine: vier Gruppen in Farbtonreihenfolge', () {
      expect(groupHues([2, 17, 36, 93, 3, 35]), [2.5, 17, 35.5, 93]);
    });

    test('Webcam: Orange (30) und Grün (40) getrennt', () {
      final g = groupHues([7, 30, 30, 40, 41, 41, 90, 91]);
      expect(g, hasLength(4));
      expect(g[1], 30);
      expect(g[2], 41);
    });

    test('drei Farben -> drei Gruppen', () {
      expect(groupHues([7, 39, 44, 41, 91, 92]), hasLength(3));
    });

    test('beliebige Farben: Pink, Gelb, Blau, Lila', () {
      final g = groupHues([165, 166, 28, 27, 115, 117, 140, 141]);
      // Pink liegt nahe 180 und zählt wie Rot vorne (negativ gefaltet).
      expect(g, [-14.5, 27.5, 116, 140.5]);
    });

    test('Dunkelrot (178) und Rot (2) sind eine Gruppe', () {
      expect(groupHues([178, 2, 3, 93]), hasLength(2));
    });

    test('mehr als vier Gruppen: die nächsten werden zusammengelegt', () {
      expect(groupHues([0, 20, 40, 60, 90, 130]), hasLength(4));
    });

    test('ohne Steine -> keine Gruppen', () {
      expect(groupHues([]), isEmpty);
    });
  });

  test('wenig Farbe (unter minColoredFraction) ist leer', () {
    final r = classifyCell(
      pixels(hue: StoneColor.cyan.hue, colored: minColoredFraction - 0.1),
    );
    expect(r.isEmpty, isTrue);
  });

  test('teilweise gefüllte Zelle ist farbig, aber weniger sicher', () {
    final full = classifyCell(pixels(hue: StoneColor.lime.hue));
    final part = classifyCell(
      pixels(
        hue: StoneColor.lime.hue,
        colored: (minColoredFraction + fullColoredFraction) / 2,
      ),
    );
    expect(part.color, StoneColor.lime.index);
    expect(part.confidence, lessThan(full.confidence));
  });

  test('Farbton genau zwischen Grün und Cyan ist unsicher', () {
    final mid = (StoneColor.lime.hue + StoneColor.cyan.hue) ~/ 2;
    expect(classifyCell(pixels(hue: mid)).uncertain, isTrue);
  });

  test('liefert Median von Farbton, Sättigung und Helligkeit', () {
    final r = classifyCell(pixels(hue: 93, s: 180, v: 220));
    expect(r.hue, 93);
    expect(r.saturation, 180);
    expect(r.value, 220);
  });

  test('keine Pixel -> leer und unsicher', () {
    final r = classifyCell(const []);
    expect(r.isEmpty, isTrue);
    expect(r.uncertain, isTrue);
  });
}
