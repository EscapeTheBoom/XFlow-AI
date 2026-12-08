import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xflow_ai/main.dart';
import 'package:xflow_ai/src/app/ai_model.dart';
import 'package:xflow_ai/src/app/analysis.dart';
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

void main() {
  testWidgets('App startet mit Startscreen und lädt gemerktes Modell', (
    tester,
  ) async {
    final selection = ModelSelection(InMemoryModelStore(AiModel.opus));
    await tester.pumpWidget(
      XFlowApp(
        animateStripe: false,
        camera: _Camera(),
        analyze: (_) async => const BoardNotFound(),
        modelSelection: selection,
        paletteStore: InMemoryPaletteStore(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(AiModel.grok.label), findsOneWidget);
    expect(find.byTooltip(Strings.shutter), findsNothing);
    expect(selection.value, AiModel.opus);
  });

  testWidgets('Home auf dem Kamera-Screen führt zum Startscreen', (
    tester,
  ) async {
    await tester.pumpWidget(
      XFlowApp(
        animateStripe: false,
        camera: _Camera(),
        analyze: (_) async => const BoardNotFound(),
        modelSelection: ModelSelection(InMemoryModelStore()),
        paletteStore: InMemoryPaletteStore(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('model-grok')));
    await tester.pumpAndSettle();
    expect(find.byTooltip(Strings.shutter), findsOneWidget);

    await tester.tap(find.byTooltip(Strings.home));
    await tester.pumpAndSettle();
    expect(find.byTooltip(Strings.shutter), findsNothing);
    expect(find.text(AiModel.grok.label), findsOneWidget);
  });
}
