import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xflow_ai/src/app/palette_memory.dart';

const red = (210, 25, 25), orange = (250, 140, 15);
const lime = (165, 225, 25), cyan = (40, 200, 230);

void main() {
  group('completePalette', () {
    test('vier erkannte Farben: unverändert', () {
      expect(
        completePalette([red, orange, lime, cyan], [cyan, cyan, cyan, cyan]),
        [red, orange, lime, cyan],
      );
    });

    test('fehlende Farbe kommt aus dem letzten Scan', () {
      // Heute: Rot, Grün, Cyan (leicht anders belichtet); Orange fehlt.
      final now = [(200, 30, 30), (160, 230, 40), (50, 190, 220)];
      expect(completePalette(now, [red, orange, lime, cyan]), [...now, orange]);
    });

    test('ohne letzten Scan: fehlende Farbe unbekannt (null)', () {
      expect(completePalette([red, lime, cyan], null), [red, lime, cyan, null]);
    });

    test('unbekannte Farbe im letzten Scan bleibt unbekannt', () {
      expect(completePalette([red, lime, cyan], [red, lime, cyan, null]), [
        red,
        lime,
        cyan,
        null,
      ]);
    });

    test('zwei fehlende Farben', () {
      expect(completePalette([lime, red], [red, orange, lime, cyan]), [
        lime,
        red,
        orange,
        cyan,
      ]);
    });
  });

  group('PaletteStore', () {
    final day = DateTime(2026, 12, 7, 18, 30);
    final sameDay = DateTime(2026, 12, 7, 23, 59);
    final nextDay = DateTime(2026, 12, 8, 0, 1);
    final palette = [red, orange, null, cyan];

    Future<void> checkStore(PaletteStore store) async {
      expect(await store.loadForDay(day), isNull);
      await store.save(palette, day);
      expect(await store.loadForDay(sameDay), palette);
      expect(await store.loadForDay(nextDay), isNull);
    }

    test('im Speicher', () => checkStore(InMemoryPaletteStore()));

    test('SharedPreferences (übersteht Neustart)', () async {
      SharedPreferences.setMockInitialValues({});
      await checkStore(SharedPrefsPaletteStore());
      // Neue Instanz liest denselben Stand.
      expect(await SharedPrefsPaletteStore().loadForDay(sameDay), palette);
    });

    test('kaputte gespeicherte Daten -> null', () async {
      SharedPreferences.setMockInitialValues({
        SharedPrefsPaletteStore.key: 'unsinn',
      });
      expect(await SharedPrefsPaletteStore().loadForDay(day), isNull);
    });
  });
}
