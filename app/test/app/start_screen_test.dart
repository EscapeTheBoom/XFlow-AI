import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xflow_ai/main.dart';
import 'package:xflow_ai/src/app/ai_model.dart';
import 'package:xflow_ai/src/app/analysis.dart';
import 'package:xflow_ai/src/app/palette_memory.dart';
import 'package:xflow_ai/src/app/photo_camera.dart';
import 'package:xflow_ai/src/app/strings.dart';
import 'package:xflow_ai/src/app/symbols.dart';

class _Camera implements PhotoCamera {
  @override
  Future<void> start() async {}

  @override
  Widget preview() => const SizedBox.expand();

  @override
  Future<Uint8List> capture() async => Uint8List(0);

  @override
  Future<void> dispose() async {}
}

void main() {
  late InMemoryModelStore store;
  late ModelSelection selection;

  Future<void> pumpApp(WidgetTester tester, {DateTime? now}) async {
    store = InMemoryModelStore();
    selection = ModelSelection(store);
    await tester.pumpWidget(
      XFlowApp(
        animateStripe: false,
        camera: _Camera(),
        analyze: (_) async => const BoardNotFound(),
        modelSelection: selection,
        paletteStore: InMemoryPaletteStore(),
        now: () => now ?? DateTime(2026, 12, 7, 22, 15),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> enterPassword(WidgetTester tester, String input) async {
    await tester.tap(find.text(AiModel.opus.label));
    await tester.pumpAndSettle();
    for (final digit in input.split('')) {
      await tester.tap(find.byKey(Key('pin-$digit')));
      await tester.pump();
    }
    await tester.tap(find.byKey(const Key('password-ok')));
    await tester.pumpAndSettle();
  }

  testWidgets('Startscreen zeigt großen Titel und beide Modelle', (
    tester,
  ) async {
    await pumpApp(tester);
    expect(find.byKey(const Key('start-title')), findsOneWidget);
    final title = tester.widget<Text>(find.byKey(const Key('start-title')));
    expect(title.data, Strings.appTitle);
    expect(title.style!.fontSize, greaterThanOrEqualTo(40));
    expect(find.text(AiModel.grok.label), findsOneWidget);
    expect(find.text(AiModel.opus.label), findsOneWidget);
    expect(find.byTooltip(Strings.shutter), findsNothing);
  });

  testWidgets('Header steht auf Start- und Kamerascreen', (tester) async {
    await pumpApp(tester);
    expect(find.byKey(const Key('app-header')), findsOneWidget);
    await tester.tap(find.text(AiModel.grok.label));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('app-header')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('app-header')),
        matching: find.text(Strings.appTitle),
      ),
      findsOneWidget,
    );
  });

  testWidgets('GROK führt direkt zur Kamera und wird gemerkt', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text(AiModel.grok.label));
    await tester.pumpAndSettle();
    expect(find.byTooltip(Strings.shutter), findsOneWidget);
    expect(selection.value, AiModel.grok);
    expect(await store.load(), AiModel.grok);
  });

  group('PIN-Feld', () {
    Future<void> open(WidgetTester tester) async {
      await pumpApp(tester);
      await tester.tap(find.text(AiModel.opus.label));
      await tester.pumpAndSettle();
    }

    int filled(WidgetTester tester) =>
        find.byKey(const Key('pin-dot-filled')).evaluate().length;

    testWidgets('eigenes Ziffernfeld statt Systemtastatur', (tester) async {
      await open(tester);
      // Kein Textfeld: Im Browser auf dem iPhone käme sonst keine Tastatur.
      expect(find.byType(TextField), findsNothing);
      for (var d = 0; d <= 9; d++) {
        expect(find.byKey(Key('pin-$d')), findsOneWidget);
      }
      expect(find.byKey(const Key('password-ok')), findsOneWidget);
      expect(find.byKey(const Key('password-back')), findsOneWidget);
    });

    testWidgets('Ziffern erscheinen nur als Punkte', (tester) async {
      await open(tester);
      expect(filled(tester), 0);
      await tester.tap(find.byKey(const Key('pin-1')));
      await tester.tap(find.byKey(const Key('pin-4')));
      await tester.pump();
      expect(filled(tester), 2);
      await tester.tap(find.byKey(const Key('pin-delete')));
      await tester.pump();
      expect(filled(tester), 1);
    });

    testWidgets('höchstens fünf Ziffern', (tester) async {
      await open(tester);
      for (var i = 0; i < 7; i++) {
        await tester.tap(find.byKey(const Key('pin-1')));
      }
      await tester.pump();
      expect(filled(tester), 5);
    });

    testWidgets('Hardware-Tastatur funktioniert auch', (tester) async {
      await pumpApp(tester, now: DateTime(2026, 12, 7, 22, 15));
      await tester.tap(find.text(AiModel.opus.label));
      await tester.pumpAndSettle();
      for (final key in [
        LogicalKeyboardKey.digit1,
        LogicalKeyboardKey.digit4,
        LogicalKeyboardKey.digit7,
        LogicalKeyboardKey.digit0,
        LogicalKeyboardKey.digit7,
        LogicalKeyboardKey.enter,
      ]) {
        await tester.sendKeyEvent(key);
      }
      await tester.pumpAndSettle();
      expect(find.byTooltip(Strings.shutter), findsOneWidget);
    });
  });

  testWidgets('OPUS mit richtigem Passwort führt zur Kamera', (tester) async {
    await pumpApp(tester, now: DateTime(2026, 12, 7, 22, 15));
    await enterPassword(tester, '14707');
    expect(find.byTooltip(Strings.shutter), findsOneWidget);
    expect(selection.value, AiModel.opus);
    expect(await store.load(), AiModel.opus);
  });

  testWidgets('Passwort hängt vom aktuellen Tag ab', (tester) async {
    await pumpApp(tester, now: DateTime(2026, 12, 25, 8));
    await enterPassword(tester, '14725');
    expect(find.byTooltip(Strings.shutter), findsOneWidget);
  });

  testWidgets('OPUS mit falschem Passwort bleibt auf dem Startscreen', (
    tester,
  ) async {
    await pumpApp(tester, now: DateTime(2026, 12, 7, 22, 15));
    await enterPassword(tester, '14708');
    expect(find.byTooltip(Strings.shutter), findsNothing);
    expect(find.byKey(const Key('start-title')), findsOneWidget);
    expect(find.byKey(const Key('wrong-password')), findsOneWidget);
    expect(selection.value, isNull);
    expect(await store.load(), isNull);
  });

  testWidgets('Abbrechen bleibt auf dem Startscreen', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text(AiModel.opus.label));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(AppSymbols.back));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('start-title')), findsOneWidget);
    expect(find.byKey(const Key('wrong-password')), findsNothing);
    expect(selection.value, isNull);
  });

  testWidgets('Gewähltes Modell ist im Widget-Baum verfügbar', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text(AiModel.grok.label));
    await tester.pumpAndSettle();
    final context = tester.element(find.byTooltip(Strings.shutter));
    expect(ModelScope.of(context).value, AiModel.grok);
  });
}
