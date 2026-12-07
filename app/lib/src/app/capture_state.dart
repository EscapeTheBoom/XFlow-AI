/// Zustand des Aufnahme-Bildschirms als reiner Reducer.
library;

import 'analysis.dart';

sealed class CaptureState {
  const CaptureState();
}

/// Kamera wird gestartet.
final class Starting extends CaptureState {
  const Starting();
}

/// Kamera nicht verfügbar. [denied]: Berechtigung verweigert.
final class CameraUnavailable extends CaptureState {
  const CameraUnavailable({required this.denied});
  final bool denied;
}

/// Live-Vorschau, Auslöser bereit.
final class Live extends CaptureState {
  const Live();
}

/// Foto wird aufgenommen und ausgewertet.
final class Busy extends CaptureState {
  const Busy();
}

/// Ergebnis der Auswertung (Lösung oder Fehler).
final class ShowingResult extends CaptureState {
  const ShowingResult(this.analysis);
  final Analysis analysis;
}

sealed class CaptureAction {
  const CaptureAction();
}

final class CameraStarted extends CaptureAction {
  const CameraStarted();
}

final class CameraFailed extends CaptureAction {
  const CameraFailed({required this.denied});
  final bool denied;
}

final class ShutterPressed extends CaptureAction {
  const ShutterPressed();
}

final class AnalysisDone extends CaptureAction {
  const AnalysisDone(this.analysis);
  final Analysis analysis;
}

final class Retake extends CaptureAction {
  const Retake();
}

/// Ungültige Übergänge liefern denselben Zustand zurück.
CaptureState reduce(CaptureState state, CaptureAction action) =>
    switch ((state, action)) {
      (Starting(), CameraStarted()) => const Live(),
      (Starting(), CameraFailed(:final denied)) => CameraUnavailable(
        denied: denied,
      ),
      (Live(), ShutterPressed()) => const Busy(),
      (Busy(), AnalysisDone(:final analysis)) => ShowingResult(analysis),
      (ShowingResult(), Retake()) => const Live(),
      _ => state,
    };
