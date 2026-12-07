import 'package:flutter_test/flutter_test.dart';
import 'package:xflow_ai/src/vision/color.dart';

void main() {
  group('rgbToHsv (OpenCV-Maßstab)', () {
    const cases = <(int, int, int), Hsv>{
      (255, 0, 0): (h: 0, s: 255, v: 255),
      (0, 255, 0): (h: 60, s: 255, v: 255),
      (0, 0, 255): (h: 120, s: 255, v: 255),
      (0, 255, 255): (h: 90, s: 255, v: 255),
      (255, 0, 255): (h: 150, s: 255, v: 255),
      (255, 128, 0): (h: 15, s: 255, v: 255),
      (255, 0, 128): (h: 165, s: 255, v: 255),
      (128, 128, 128): (h: 0, s: 0, v: 128),
      (0, 0, 0): (h: 0, s: 0, v: 0),
      (150, 50, 50): (h: 0, s: 170, v: 150),
    };
    for (final MapEntry(key: (r, g, b), value: hsv) in cases.entries) {
      test('($r, $g, $b) -> $hsv', () {
        expect(rgbToHsv(r, g, b), hsv);
      });
    }

    test('Farbton bleibt unter 180', () {
      // 359,x Grad darf nicht auf 180 runden.
      expect(rgbToHsv(255, 0, 1).h, lessThan(180));
    });
  });

  test('StoneColor.index ist der Farbwert im Solver (Rot 0 … Cyan 3)', () {
    expect(StoneColor.values.map((c) => c.name), [
      'red',
      'orange',
      'lime',
      'cyan',
    ]);
  });
}
