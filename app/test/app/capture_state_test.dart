import 'package:flutter_test/flutter_test.dart';
import 'package:xflow_ai/src/app/analysis.dart';
import 'package:xflow_ai/src/app/capture_state.dart';

const _solved = Solved(
  palette: [(255, 0, 0)],
  given: [
    [0, null, null, null],
    [null, null, null, null],
    [null, null, null, null],
    [null, null, null, null],
  ],
  solution: [
    [0, 1, 2, 3],
    [2, 3, 0, 1],
    [1, 0, 3, 2],
    [3, 2, 1, 0],
  ],
);

void main() {
  group('Kamerastart', () {
    test('Starting + CameraStarted -> Live', () {
      expect(reduce(const Starting(), const CameraStarted()), isA<Live>());
    });

    test(
      'Starting + CameraFailed -> CameraUnavailable (denied übernommen)',
      () {
        final s = reduce(const Starting(), const CameraFailed(denied: true));
        expect(s, isA<CameraUnavailable>());
        expect((s as CameraUnavailable).denied, isTrue);
        final t = reduce(const Starting(), const CameraFailed(denied: false));
        expect((t as CameraUnavailable).denied, isFalse);
      },
    );
  });

  group('Aufnahme', () {
    test('Live + ShutterPressed -> Busy', () {
      expect(reduce(const Live(), const ShutterPressed()), isA<Busy>());
    });

    test('Busy + AnalysisDone -> ShowingResult mit der Analyse', () {
      final s = reduce(const Busy(), const AnalysisDone(_solved));
      expect(s, isA<ShowingResult>());
      expect((s as ShowingResult).analysis, same(_solved));
    });

    test('Fehlerergebnis wird ebenso angezeigt', () {
      final s = reduce(const Busy(), const AnalysisDone(BoardNotFound()));
      expect((s as ShowingResult).analysis, isA<BoardNotFound>());
    });

    test('ShowingResult + Retake -> Live', () {
      expect(reduce(const ShowingResult(_solved), const Retake()), isA<Live>());
    });
  });

  group('ungültige Übergänge ändern nichts', () {
    // Fabriken statt fertiger Zustände, damit nichts beim Sammeln läuft.
    final cases = <String, (CaptureState Function(), CaptureAction)>{
      'Auslöser während Auswertung': (
        () => const Busy(),
        const ShutterPressed(),
      ),
      'Auslöser beim Start': (() => const Starting(), const ShutterPressed()),
      'Auslöser auf Ergebnis': (
        () => const ShowingResult(_solved),
        const ShutterPressed(),
      ),
      'verspätete Analyse in Live': (
        () => const Live(),
        const AnalysisDone(_solved),
      ),
      'Retake in Live': (() => const Live(), const Retake()),
      'Retake ohne Kamera': (
        () => const CameraUnavailable(denied: true),
        const Retake(),
      ),
    };
    for (final MapEntry(key: name, value: (make, action)) in cases.entries) {
      test(name, () {
        final state = make();
        expect(reduce(state, action), same(state));
      });
    }
  });
}
