import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xflow_ai/src/app/analysis.dart';
import 'package:xflow_ai/src/app/board_view.dart';
import 'package:xflow_ai/src/app/photo_camera.dart';
import 'package:xflow_ai/src/app/solve_screen.dart';
import 'package:xflow_ai/src/app/strings.dart';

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

const _shutter = Key('shutter');
const _retake = Key('retake');

Future<void> _pump(
  WidgetTester tester,
  PhotoCamera camera, {
  Analyzer? analyze,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: SolveScreen(
        camera: camera,
        analyze: analyze ?? (_) async => const BoardNotFound(),
      ),
    ),
  );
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

  testWidgets('Kamerazugriff verweigert: Hinweis, kein Auslöser', (
    tester,
  ) async {
    await _pump(
      tester,
      FakeCamera(startError: const CameraStartException(denied: true)),
    );
    expect(find.text(Strings.cameraDenied), findsOneWidget);
    expect(find.byKey(_shutter), findsNothing);
  });

  testWidgets('andere Kamerafehler: allgemeiner Hinweis', (tester) async {
    await _pump(tester, FakeCamera(startError: StateError('kaputt')));
    expect(find.text(Strings.cameraUnavailable), findsOneWidget);
    expect(find.byKey(_shutter), findsNothing);
  });

  testWidgets('Auslöser: Foto geht an die Auswertung, Lösung erscheint', (
    tester,
  ) async {
    final pending = Completer<Analysis>();
    Uint8List? received;
    final camera = FakeCamera();
    await _pump(
      tester,
      camera,
      analyze: (bytes) {
        received = bytes;
        return pending.future;
      },
    );

    await _shoot(tester);
    expect(received, same(_photo));
    // Während der Auswertung: Fortschritt, kein zweiter Auslöser.
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.tap(find.byKey(_shutter), warnIfMissed: false);
    await tester.pump();
    expect(camera.captures, 1);

    pending.complete(const Solved(given: _given, solution: _solution));
    await tester.pump();
    await tester.pump();

    expect(find.text(Strings.solution), findsOneWidget);
    expect(find.byKey(const Key('fake-preview')), findsNothing);
    final board = tester.widget<BoardView>(find.byType(BoardView));
    expect(board.solution, _solution);
    expect(board.given, _given);
    expect(find.byKey(_retake), findsOneWidget);
  });

  testWidgets('Neues Foto führt zurück zur Vorschau', (tester) async {
    await _pump(
      tester,
      FakeCamera(),
      analyze: (_) async => const Solved(given: _given, solution: _solution),
    );
    await _shoot(tester);
    await tester.tap(find.byKey(_retake));
    await tester.pump();
    expect(find.byKey(const Key('fake-preview')), findsOneWidget);
    expect(find.byKey(_shutter), findsOneWidget);
    expect(find.byType(BoardView), findsNothing);
  });

  for (final (name, analysis, text) in [
    ('Rahmen nicht gefunden', () => const BoardNotFound(), Strings.boardNotFound),
    ('keine Lösung', () => const NoSolutionFound(), Strings.noSolution),
    ('Foto unlesbar', () => const PhotoUnreadable(), Strings.photoUnreadable),
  ]) {
    testWidgets('Fehler „$name“: Hinweis und Neues Foto', (tester) async {
      await _pump(tester, FakeCamera(), analyze: (_) async => analysis());
      await _shoot(tester);
      expect(find.text(text), findsOneWidget);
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
    expect(find.text(Strings.photoUnreadable), findsOneWidget);
    expect(find.byKey(_retake), findsOneWidget);
  });

  testWidgets('Bildschirm schließen gibt die Kamera frei', (tester) async {
    final camera = FakeCamera();
    await _pump(tester, camera);
    await tester.pumpWidget(const SizedBox());
    expect(camera.disposed, isTrue);
  });
}
