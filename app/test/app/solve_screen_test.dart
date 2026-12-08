import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xflow_ai/src/app/ai_model.dart';
import 'package:xflow_ai/src/app/analysis.dart';
import 'package:xflow_ai/src/app/board_view.dart';
import 'package:xflow_ai/src/app/palette_memory.dart';
import 'package:xflow_ai/src/app/photo_camera.dart';
import 'package:xflow_ai/src/app/solve_screen.dart';
import 'package:xflow_ai/src/app/strings.dart';
import 'package:xflow_ai/src/app/symbols.dart';
import 'package:xflow_ai/src/solver/solver.dart' show ForcedSolution;

final _photo = Uint8List.fromList([9, 8, 7]);

class FakeCamera implements PhotoCamera {
  FakeCamera({this.startError, this.captureError});

  final Object? startError;
  final Object? captureError;
  var disposed = false;
  var captures = 0;

  @override
  Future<void> start() async {
    if (startError != null) throw startError!;
  }

  @override
  Widget preview() => const ColoredBox(
    key: Key('fake-preview'),
    color: Colors.black,
    child: SizedBox.expand(),
  );

  @override
  Future<Uint8List> capture() async {
    captures++;
    if (captureError != null) throw captureError!;
    return _photo;
  }

  @override
  Future<void> dispose() async => disposed = true;
}

const _given = [
  [0, null, null, 3],
  [null, 3, 0, null],
  [1, null, null, 2],
  [null, 2, 1, null],
];
const _solution = [
  [0, 1, 2, 3],
  [2, 3, 0, 1],
  [1, 0, 3, 2],
  [3, 2, 1, 0],
];

const _red = (210, 25, 25), _orange = (250, 140, 15);
const _lime = (165, 225, 25), _cyan = (40, 200, 230);
const _palette = [_red, _orange, _lime, _cyan];

const _shutter = Key('shutter');
const _retake = Key('retake');
const _home = Key('home');

final _today = DateTime(2026, 12, 7, 18);

Future<void> _pump(
  WidgetTester tester,
  PhotoCamera camera, {
  Analyzer? analyze,
  PaletteStore? store,
  DateTime? now,
  AiModel? model,
}) async {
  Widget screen = SolveScreen(
    camera: camera,
    analyze: analyze ?? (_) async => const BoardNotFound(),
    paletteStore: store ?? InMemoryPaletteStore(),
    clock: () => now ?? _today,
  );
  if (model != null) {
    final selection = ModelSelection(InMemoryModelStore(model))..value = model;
    screen = ModelScope(selection: selection, child: screen);
  }
  await tester.pumpWidget(MaterialApp(home: screen));
  await tester.pump();
  await tester.pump();
}

Future<void> _shoot(WidgetTester tester) async {
  await tester.tap(find.byKey(_shutter));
  await tester.pump();
  await tester.pump();
  await tester.pump();
}

void main() {
  testWidgets('nach dem Start: Vorschau und Auslöser', (tester) async {
    await _pump(tester, FakeCamera());
    expect(find.byKey(const Key('fake-preview')), findsOneWidget);
    expect(find.byKey(_shutter), findsOneWidget);
  });

  testWidgets('Vorschau quadratisch und so breit wie möglich', (tester) async {
    await _pump(tester, FakeCamera());
    final area = tester.getSize(find.byKey(const Key('camera-area')));
    final frame = tester.getSize(find.byKey(const Key('camera-frame')));
    expect(frame.width, frame.height);
    expect(frame.width, closeTo(area.shortestSide, 1));
    expect(
      tester.getCenter(find.byKey(const Key('camera-frame'))),
      offsetMoreOrLessEquals(
        tester.getCenter(find.byKey(const Key('camera-area'))),
        epsilon: 1,
      ),
    );
  });

  testWidgets('Kamerazugriff verweigert: Hinweis, kein Auslöser', (
    tester,
  ) async {
    await _pump(
      tester,
      FakeCamera(startError: const CameraStartException(denied: true)),
    );
    expect(find.byIcon(AppSymbols.cameraDenied), findsOneWidget);
    expect(find.byKey(_shutter), findsNothing);
  });

  testWidgets('andere Kamerafehler: allgemeiner Hinweis', (tester) async {
    await _pump(tester, FakeCamera(startError: StateError('kaputt')));
    expect(find.byIcon(AppSymbols.cameraUnavailable), findsOneWidget);
    expect(find.byKey(_shutter), findsNothing);
  });

  testWidgets('GROK: Foto geht an die Auswertung, Lösung erscheint', (
    tester,
  ) async {
    final pending = Completer<Analysis>();
    Uint8List? received;
    final camera = FakeCamera();
    await _pump(
      tester,
      camera,
      model: AiModel.grok,
      analyze: (bytes) {
        received = bytes;
        return pending.future;
      },
    );

    await _shoot(tester);
    expect(received, same(_photo));
    // Während der Auswertung: Fortschritt, kein zweiter Auslöser.
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byKey(_shutter), findsNothing);
    expect(camera.captures, 1);

    pending.complete(
      const Solved(given: _given, solution: _solution, palette: _palette),
    );
    await tester.pump();
    await tester.pump();

    expect(find.byKey(const Key('fake-preview')), findsNothing);
    final board = tester.widget<BoardView>(find.byType(BoardView));
    expect(board.solution, _solution);
    expect(board.given, _given);
    // GROK: fotografierte Felder abgedunkelt statt weißer Punkte.
    expect(board.darkenGiven, isTrue);
    expect(find.byKey(_retake), findsOneWidget);
  });

  group('Farben', () {
    // Vorgaben ohne Farbe 3; die Lösung braucht sie trotzdem.
    const given3 = [
      [0, null, null, null],
      [null, null, 0, null],
      [1, null, null, 2],
      [null, 2, 1, null],
    ];
    const detected = [_red, _orange, _lime];

    Future<BoardView> solveWith(
      WidgetTester tester,
      PaletteStore store, {
      List<(int, int, int)> palette = detected,
      DateTime? now,
    }) async {
      await _pump(
        tester,
        FakeCamera(),
        store: store,
        now: now,
        model: AiModel.grok,
        analyze: (_) async =>
            Solved(given: given3, solution: _solution, palette: palette),
      );
      await _shoot(tester);
      return tester.widget<BoardView>(find.byType(BoardView));
    }

    testWidgets('alle vier Farben erkannt: Anzeige und Speichern', (
      tester,
    ) async {
      final store = InMemoryPaletteStore();
      final board = await solveWith(tester, store, palette: _palette);
      expect(board.colors, _palette);
      expect(await store.loadForDay(_today), _palette);
    });

    testWidgets('fehlende Farbe aus dem letzten Scan von heute', (
      tester,
    ) async {
      final store = InMemoryPaletteStore();
      await store.save(_palette, _today.subtract(const Duration(hours: 2)));
      final board = await solveWith(tester, store);
      expect(board.colors, [...detected, _cyan]);
    });

    testWidgets('letzter Scan von gestern zählt nicht: Fragezeichen', (
      tester,
    ) async {
      final store = InMemoryPaletteStore();
      await store.save(_palette, _today.subtract(const Duration(days: 1)));
      final board = await solveWith(tester, store);
      expect(board.colors, [...detected, null]);
      expect(find.text('?'), findsWidgets);
    });

    testWidgets('ohne früheren Scan: Fragezeichen', (tester) async {
      final board = await solveWith(tester, InMemoryPaletteStore());
      expect(board.colors, [...detected, null]);
    });
  });

  testWidgets('Neues Foto führt zurück zur Vorschau', (tester) async {
    await _pump(
      tester,
      FakeCamera(),
      analyze: (_) async =>
          const Solved(given: _given, solution: _solution, palette: _palette),
    );
    await _shoot(tester);
    await tester.tap(find.byKey(_retake));
    await tester.pump();
    expect(find.byKey(const Key('fake-preview')), findsOneWidget);
    expect(find.byKey(_shutter), findsOneWidget);
    expect(find.byType(BoardView), findsNothing);
  });

  for (final (name, analysis, symbol) in [
    (
      'Rahmen nicht gefunden',
      () => const BoardNotFound(),
      AppSymbols.boardNotFound,
    ),
    ('keine Lösung', () => const NoSolutionFound(), AppSymbols.noSolution),
    (
      'Foto unlesbar',
      () => const PhotoUnreadable(),
      AppSymbols.photoUnreadable,
    ),
  ]) {
    testWidgets('Fehler „$name“: Symbol und Neues Foto', (tester) async {
      await _pump(tester, FakeCamera(), analyze: (_) async => analysis());
      await _shoot(tester);
      expect(find.byIcon(symbol), findsOneWidget);
      expect(
        tester.widget<Icon>(find.byIcon(symbol)).size,
        greaterThanOrEqualTo(160),
      );
      expect(find.byType(BoardView), findsNothing);
      await tester.tap(find.byKey(_retake));
      await tester.pump();
      expect(find.byKey(_shutter), findsOneWidget);
    });
  }

  testWidgets('Aufnahme schlägt fehl: Foto-unlesbar-Hinweis', (tester) async {
    var analyzed = false;
    await _pump(
      tester,
      FakeCamera(captureError: StateError('kein Bild')),
      analyze: (_) async {
        analyzed = true;
        return const BoardNotFound();
      },
    );
    await _shoot(tester);
    expect(analyzed, isFalse);
    expect(find.byIcon(AppSymbols.photoUnreadable), findsOneWidget);
    expect(find.byKey(_retake), findsOneWidget);
  });

  group('Neues-Foto-Knopf', () {
    testWidgets('rund und so groß wie der Auslöser, KI-Symbol mit Plus', (
      tester,
    ) async {
      await _pump(
        tester,
        FakeCamera(),
        analyze: (_) async =>
            const Solved(given: _given, solution: _solution, palette: _palette),
      );
      final shutterSize = tester.getSize(find.byKey(_shutter));
      await _shoot(tester);

      final retake = find.byKey(_retake);
      expect(tester.getSize(retake), shutterSize);
      expect(
        tester.widget<FloatingActionButton>(retake).shape,
        const CircleBorder(),
      );
      expect(
        find.descendant(of: retake, matching: find.byIcon(Icons.auto_awesome)),
        findsOneWidget,
      );
      // Ohne „+“.
      expect(
        find.descendant(of: retake, matching: find.byIcon(Icons.add)),
        findsNothing,
      );
      // Keine Beschriftung mehr, nur noch Tooltip.
      expect(find.text(Strings.retake), findsNothing);
      expect(find.byTooltip(Strings.retake), findsOneWidget);
    });

    testWidgets('auch bei Fehlern rund und gleich groß', (tester) async {
      await _pump(tester, FakeCamera());
      final shutterSize = tester.getSize(find.byKey(_shutter));
      await _shoot(tester);
      expect(tester.getSize(find.byKey(_retake)), shutterSize);
    });
  });

  group('Home-Knopf', () {
    Future<void> pumpPushed(WidgetTester tester, Analyzer analyze) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => SolveScreen(
                      camera: FakeCamera(),
                      analyze: analyze,
                      paletteStore: InMemoryPaletteStore(),
                      clock: () => _today,
                    ),
                  ),
                ),
                child: const Text('Startscreen'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Startscreen'));
      await tester.pumpAndSettle();
    }

    testWidgets('oben links, führt zurück zum Startscreen', (tester) async {
      await pumpPushed(tester, (_) async => const BoardNotFound());
      final home = find.byKey(_home);
      expect(home, findsOneWidget);
      expect(
        find.descendant(of: home, matching: find.byIcon(Icons.home)),
        findsOneWidget,
      );
      expect(find.byTooltip(Strings.home), findsOneWidget);
      final topLeft = tester.getTopLeft(home);
      expect(topLeft.dx, lessThan(40));
      expect(topLeft.dy, lessThan(40));

      await tester.tap(home);
      await tester.pumpAndSettle();
      expect(find.byType(SolveScreen), findsNothing);
      expect(find.text('Startscreen'), findsOneWidget);
    });

    testWidgets('auch auf der Lösung sichtbar', (tester) async {
      await pumpPushed(
        tester,
        (_) async =>
            const Solved(given: _given, solution: _solution, palette: _palette),
      );
      await _shoot(tester);
      expect(find.byType(BoardView), findsOneWidget);
      await tester.tap(find.byKey(_home));
      await tester.pumpAndSettle();
      expect(find.text('Startscreen'), findsOneWidget);
    });

    testWidgets('auch wenn die Kamera fehlt', (tester) async {
      await _pump(
        tester,
        FakeCamera(startError: const CameraStartException(denied: true)),
      );
      expect(find.byKey(_home), findsOneWidget);
    });
  });

  testWidgets('Bildschirm schließen gibt die Kamera frei', (tester) async {
    final camera = FakeCamera();
    await _pump(tester, camera);
    await tester.pumpWidget(const SizedBox());
    expect(camera.disposed, isTrue);
  });

  group('unlösbares Rätsel', () {
    // Zweimal Rot in Zeile 0; erzwungen mit Joker auf (0,0).
    const given = [
      [0, null, 0, null],
      [null, null, null, null],
      [null, null, null, null],
      [null, null, null, null],
    ];
    const forced = ForcedSolution(
      [
        [1, 2, 0, 3],
        [3, 0, 1, 2],
        [2, 1, 3, 0],
        [0, 3, 2, 1],
      ],
      {(0, 0)},
    );
    const none = NoSolutionFound(
      given: given,
      palette: _palette,
      forced: forced,
    );
    const badge = Key('invalid-badge');

    Future<void> show(
      WidgetTester tester,
      NoSolutionFound analysis, {
      AiModel? model,
    }) async {
      await _pump(
        tester,
        FakeCamera(),
        model: model,
        analyze: (_) async => analysis,
      );
      await _shoot(tester);
    }

    void expectInvalid(WidgetTester tester) {
      final board = tester.widget<BoardView>(find.byType(BoardView));
      expect(board.solution, given);
      expect(board.jokers, isEmpty);
      expect(find.byKey(badge), findsOneWidget);
      expect(find.byIcon(AppSymbols.invalid), findsOneWidget);
      expect(find.text(Strings.invalid), findsNothing);
      expect(find.byKey(_retake), findsOneWidget);
    }

    testWidgets('OPUS: Vorgaben, Rest schwarz, rotes UNGÜLTIG', (tester) async {
      await show(tester, none, model: AiModel.opus);
      expectInvalid(tester);
      final icon = tester.widget<Icon>(find.byIcon(AppSymbols.invalid));
      expect(icon.color, Colors.red);
      expect(icon.size, greaterThanOrEqualTo(80));
    });

    testWidgets('GROK: erzwungene Lösung mit Joker, kein UNGÜLTIG', (
      tester,
    ) async {
      await show(tester, none, model: AiModel.grok);
      final board = tester.widget<BoardView>(find.byType(BoardView));
      expect(board.solution, forced.solution);
      expect(board.jokers, forced.jokers);
      expect(board.darkenGiven, isTrue);
      expect(board.given, given);
      expect(board.colors, _palette);
      expect(find.byKey(badge), findsNothing);
    });

    testWidgets('GROK ohne erzwungene Lösung (falsche Form): UNGÜLTIG', (
      tester,
    ) async {
      await show(
        tester,
        const NoSolutionFound(given: given, palette: _palette),
        model: AiModel.grok,
      );
      expectInvalid(tester);
    });

    testWidgets('ohne Modellwahl wie OPUS', (tester) async {
      await show(tester, none);
      expectInvalid(tester);
    });

    testWidgets('Farben werden auch hier gemerkt', (tester) async {
      final store = InMemoryPaletteStore();
      await _pump(
        tester,
        FakeCamera(),
        store: store,
        model: AiModel.grok,
        analyze: (_) async => none,
      );
      await _shoot(tester);
      expect(await store.loadForDay(_today), _palette);
    });
  });

  group('OPUS prüft nur, zeigt keine Lösung', () {
    // Vollständig fotografiert, korrekt.
    const full = _solution;
    // Vollständig fotografiert, aber zwei Felder vertauscht.
    const fullWrong = [
      [1, 0, 2, 3],
      [2, 3, 0, 1],
      [1, 0, 3, 2],
      [3, 2, 1, 0],
    ];

    Future<BoardView> check(WidgetTester tester, Analysis analysis) async {
      await _pump(
        tester,
        FakeCamera(),
        model: AiModel.opus,
        analyze: (_) async => analysis,
      );
      await _shoot(tester);
      return tester.widget<BoardView>(find.byType(BoardView));
    }

    testWidgets('lösbar: nur Vorgaben, grünes LÖSBAR', (tester) async {
      final board = await check(
        tester,
        const Solved(given: _given, solution: _solution, palette: _palette),
      );
      expect(board.solution, _given);
      expect(board.jokers, isEmpty);
      expect(board.darkenGiven, isFalse);
      expect(find.byKey(const Key('valid-badge')), findsOneWidget);
      final icon = tester.widget<Icon>(find.byIcon(AppSymbols.solvable));
      expect(icon.color, Colors.green);
      expect(icon.size, greaterThanOrEqualTo(80));
      expect(find.text(Strings.solvable), findsNothing);
      expect(find.byKey(const Key('invalid-badge')), findsNothing);
    });

    testWidgets('komplett ausgefüllt und richtig: KORREKT', (tester) async {
      final board = await check(
        tester,
        const Solved(given: full, solution: full, palette: _palette),
      );
      expect(board.solution, full);
      expect(find.byIcon(AppSymbols.correct), findsOneWidget);
      expect(find.byIcon(AppSymbols.solvable), findsNothing);
      expect(find.byKey(const Key('valid-badge')), findsOneWidget);
    });

    testWidgets('komplett ausgefüllt und falsch: UNGÜLTIG', (tester) async {
      final board = await check(
        tester,
        const NoSolutionFound(given: fullWrong, palette: _palette),
      );
      expect(board.solution, fullWrong);
      expect(find.byKey(const Key('invalid-badge')), findsOneWidget);
      expect(find.byIcon(AppSymbols.invalid), findsOneWidget);
      expect(find.byKey(const Key('valid-badge')), findsNothing);
    });

    testWidgets('ohne Modellwahl wie OPUS: keine Lösung', (tester) async {
      await _pump(
        tester,
        FakeCamera(),
        analyze: (_) async =>
            const Solved(given: _given, solution: _solution, palette: _palette),
      );
      await _shoot(tester);
      final board = tester.widget<BoardView>(find.byType(BoardView));
      expect(board.solution, _given);
      expect(find.byIcon(AppSymbols.solvable), findsOneWidget);
    });
  });
}
