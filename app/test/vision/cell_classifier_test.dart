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
      expect(r.color, color);
      expect(r.confidence, greaterThan(0.9));
      expect(r.uncertain, isFalse);
    });
  }

  test('Dunkelrot jenseits von 0 (Hue 178) zählt als Rot', () {
    final r = classifyCell(pixels(hue: 178, s: 170, v: 150));
    expect(r.color, StoneColor.red);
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

  test('kalibrierte Farbtöne: Hue 30 ist Orange, wenn Grün bei 41 liegt', () {
    final hues = {
      ...defaultHues,
      StoneColor.orange: 30.0,
      StoneColor.lime: 41.0,
    };
    final r = classifyCell(pixels(hue: 30), hues: hues);
    expect(r.color, StoneColor.orange);
    expect(r.uncertain, isFalse);
  });

  group('calibrateHues', () {
    CellReading stone(double hue) => CellReading(
      color: StoneColor.lime,
      confidence: 1,
      coloredFraction: 1,
      hue: hue,
    );
    const empty = CellReading(color: null, confidence: 1, coloredFraction: 0);

    test('Webcam: zwei Gruppen zwischen Rot und Cyan -> Orange und Grün', () {
      final h = calibrateHues([
        stone(7),
        stone(30),
        stone(30),
        stone(40),
        stone(41),
        stone(41),
        stone(90),
        stone(91),
        empty,
      ]);
      expect(h[StoneColor.red], 7);
      expect(h[StoneColor.orange], 30);
      expect(h[StoneColor.lime], closeTo(40.5, 0.6));
      expect(h[StoneColor.cyan], closeTo(90.5, 0.6));
    });

    test('eine Gruppe bei 41 ist Grün, Orange bleibt beim Standard', () {
      final h = calibrateHues([stone(7), stone(39), stone(44), stone(92)]);
      expect(h[StoneColor.lime], closeTo(41.5, 1));
      expect(h[StoneColor.orange], defaultHues[StoneColor.orange]);
    });

    test('Referenzfoto bleibt bei den Standardfarben', () {
      final h = calibrateHues([stone(2), stone(17), stone(36), stone(93)]);
      expect(h, defaultHues);
    });

    test('zu weit vom Standard entfernte Gruppen -> Standard', () {
      // Zwei grüne Gruppen (36 und 46): 36 ist zu weit weg von Orange.
      final h = calibrateHues([stone(36), stone(36), stone(46), stone(47)]);
      expect(h, defaultHues);
    });

    test('ohne Steine -> Standard', () {
      expect(calibrateHues([empty]), defaultHues);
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
    expect(part.color, StoneColor.lime);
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
