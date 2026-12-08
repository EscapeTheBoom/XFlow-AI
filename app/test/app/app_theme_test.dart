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

Future<void> _pumpApp(WidgetTester tester) async {
  await tester.pumpWidget(
    XFlowApp(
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
    testWidgets('steht dezent auf dem Startscreen', (tester) async {
      await _pumpApp(tester);
      final footer = find.byKey(const Key('start-footer'));
      expect(footer, findsOneWidget);
      expect(find.text(Strings.footer), findsOneWidget);
      final style = tester.widget<Text>(find.text(Strings.footer)).style!;
      expect(style.fontSize, lessThanOrEqualTo(13));
      expect(style.color!.a, lessThan(0.7));
    });

    testWidgets('nicht auf dem Kamerascreen', (tester) async {
      await _pumpApp(tester);
      await tester.tap(find.text(AiModel.grok.label));
      await tester.pumpAndSettle();
      expect(find.text(Strings.footer), findsNothing);
    });
  });

  test('Footer-Text', () {
    expect(Strings.footer, 'X:Flow AI by Michael Cramer | www.x-flow.info');
  });
}
