import 'package:flutter_test/flutter_test.dart';
import 'package:xflow_ai/src/app/joker_color.dart';
import 'package:xflow_ai/src/vision/color.dart';

const _red = (210, 25, 25), _orange = (250, 140, 15);
const _lime = (165, 225, 25), _cyan = (40, 200, 230);

int _hue(RgbColor c) => rgbToHsv(c.$1, c.$2, c.$3).h;

void main() {
  test('Grün und Cyan auf dem Brett: Ton liegt dazwischen', () {
    final joker = jokerColor([_red, _orange, _lime, _cyan]);
    expect(_hue(joker), greaterThan(_hue(_lime)));
    expect(_hue(joker), lessThan(_hue(_cyan)));
    // Nah an beiden (kaum unterscheidbar): Mittel der beiden Steinfarben.
    expect(joker, (
      ((165 + 40) / 2).round(),
      ((225 + 200) / 2).round(),
      ((25 + 230) / 2).round(),
    ));
  });

  test('Reihenfolge der Palette egal', () {
    expect(
      jokerColor([_cyan, _lime, _red, _orange]),
      jokerColor([_red, _orange, _lime, _cyan]),
    );
  });

  test('ohne Grün oder Cyan: fester Grün-Blau-Ton', () {
    for (final palette in [
      [_red, _orange, _lime],
      [_red, _orange, null, _cyan],
      <RgbColor?>[],
    ]) {
      final joker = jokerColor(palette);
      expect(joker, fallbackJokerColor, reason: '$palette');
      expect(_hue(joker), inInclusiveRange(_hue(_lime) + 1, _hue(_cyan) - 1));
    }
  });
}
