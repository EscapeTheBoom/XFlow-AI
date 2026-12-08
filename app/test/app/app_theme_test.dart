import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xflow_ai/main.dart';
import 'package:xflow_ai/src/app/ai_model.dart';
import 'package:xflow_ai/src/app/analysis.dart';
import 'package:xflow_ai/src/app/app_theme.dart';
import 'package:xflow_ai/src/app/palette_memory.dart';
import 'package:xflow_ai/src/app/photo_camera.dart';
import 'package:xflow_ai/src/app/strings.dart';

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

Future<void> _pumpApp(
  WidgetTester tester, {
  Future<void> Function(Uri)? openUrl,
}) async {
  await tester.pumpWidget(
    XFlowApp(
      animateStripe: false,
      openUrl: openUrl ?? (_) async {},
      camera: _Camera(),
      analyze: (_) async => const BoardNotFound(),
      modelSelection: ModelSelection(InMemoryModelStore()),
      paletteStore: InMemoryPaletteStore(),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('Fjalla One', () {
    test('liegt als Asset in der App', () async {
      final data = await rootBundle.load(AppTheme.fontAsset);
      expect(data.lengthInBytes, greaterThan(10000));
    });

    test('ist für alle Textstile des Themes gesetzt', () {
      final text = AppTheme.dark().textTheme;
      for (final style in [
        text.displayLarge,
        text.headlineMedium,
        text.titleLarge,
        text.bodyMedium,
        text.labelLarge,
      ]) {
        expect(style!.fontFamily, AppTheme.fontFamily);
      }
    });

    test('OFL-Lizenz steht im Lizenzverzeichnis der App', () async {
      AppTheme.registerFontLicense();
      final entries = await LicenseRegistry.licenses.toList();
      expect(
        entries.any(
          (e) =>
              e.packages.contains('Fjalla One') &&
              e.paragraphs.any((p) => p.text.contains('Open Font License')),
        ),
        isTrue,
      );
    });

    testWidgets('App nutzt das Theme, Header in Fjalla One', (tester) async {
      await _pumpApp(tester);
      final context = tester.element(find.byKey(const Key('start-title')));
      expect(
        Theme.of(context).textTheme.bodyMedium!.fontFamily,
        AppTheme.fontFamily,
      );
      final header = tester.widget<RichText>(
        find.descendant(
          of: find.byKey(const Key('app-header')),
          matching: find.byType(RichText),
        ),
      );
      expect(header.text.style!.fontFamily, AppTheme.fontFamily);
    });
  });

  group('Footer', () {
    testWidgets('füllt die Breite des Startscreens', (tester) async {
      await _pumpApp(tester);
      final footer = find.byKey(const Key('start-footer'));
      expect(footer, findsOneWidget);
      expect(find.text(Strings.footer), findsOneWidget);
      final screen = tester.getSize(find.byType(MaterialApp)).width;
      final text = tester.getSize(find.text(Strings.footer)).width;
      expect(text, greaterThan(screen * 0.8));
    });

    testWidgets('Tippen öffnet x-flow.info im Browser', (tester) async {
      final opened = <Uri>[];
      await _pumpApp(tester, openUrl: (uri) async => opened.add(uri));
      await tester.tap(find.byKey(const Key('start-footer')));
      await tester.pump();
      expect(opened, [Uri.parse('https://www.x-flow.info')]);
    });

    testWidgets('nicht auf dem Kamerascreen', (tester) async {
      await _pumpApp(tester);
      await tester.tap(find.text(AiModel.grok.label));
      await tester.pumpAndSettle();
      expect(find.text(Strings.footer), findsNothing);
    });
  });

  testWidgets('sprachunabhängig: nur Titel, Modelle und Footer als Text', (
    tester,
  ) async {
    final allowed = {
      for (var d = 0; d <= 9; d++) '$d',
      Strings.appTitle,
      Strings.footer,
      'GROK 4.3',
      'OPUS 5.5',
    };
    Iterable<String?> texts() =>
        find.byType(Text).evaluate().map((e) => (e.widget as Text).data);
    await _pumpApp(tester);
    expect(texts().toSet().difference(allowed), isEmpty);
    await tester.tap(find.text(AiModel.opus.label));
    await tester.pumpAndSettle();
    expect(texts().toSet().difference(allowed), isEmpty, reason: 'Dialog');
    await tester.tap(find.byKey(const Key('password-back')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(AiModel.grok.label));
    await tester.pumpAndSettle();
    expect(texts().toSet().difference(allowed), isEmpty, reason: 'Kamera');
    await tester.tap(find.byKey(const Key('shutter')));
    await tester.pumpAndSettle();
    expect(texts().toSet().difference(allowed), isEmpty, reason: 'Fehler');
  });

  group('laufende Farblinie', () {
    double phase(WidgetTester tester) =>
        (tester
                    .widget<CustomPaint>(
                      find.descendant(
                        of: find.byKey(const Key('header-stripe')),
                        matching: find.byType(CustomPaint),
                      ),
                    )
                    .painter!
                as StripePainter)
            .phase;

    Future<void> pumpAnimated(WidgetTester tester) async {
      await tester.pumpWidget(
        XFlowApp(
          camera: _Camera(),
          analyze: (_) async => const BoardNotFound(),
          modelSelection: ModelSelection(InMemoryModelStore()),
          paletteStore: InMemoryPaletteStore(),
          openUrl: (_) async {},
        ),
      );
      await tester.pump();
    }

    testWidgets('wandert langsam und im Kreis', (tester) async {
      await pumpAnimated(tester);
      final start = phase(tester);
      await tester.pump(const Duration(seconds: 1));
      final later = phase(tester);
      expect(later, isNot(start));
      // Langsam: in einer Sekunde weniger als ein Viertel der Breite.
      expect((later - start).abs(), lessThan(0.25));
      await tester.pump(StripePainter.period - const Duration(seconds: 1));
      expect(phase(tester), closeTo(start, 0.01));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('steht still, wenn abgeschaltet', (tester) async {
      await _pumpApp(tester);
      final start = phase(tester);
      await tester.pump(const Duration(seconds: 2));
      expect(phase(tester), start);
    });
  });

  testWidgets('Header größer, Farblinie 3 px', (tester) async {
    await _pumpApp(tester);
    final header = find.byKey(const Key('app-header'));
    final title = tester.widget<Text>(
      find.descendant(of: header, matching: find.text(Strings.appTitle)),
    );
    expect(title.style!.fontSize, greaterThanOrEqualTo(24));
    final stripe = find.byKey(const Key('header-stripe'));
    expect(tester.getSize(stripe).height, 3);
  });

  test('Footer-Text', () {
    expect(Strings.footer, 'X:Flow AI by Michael Cramer | www.x-flow.info');
  });
}
