/// Die auf dem Startscreen gewählte KI-Variante, app-weit verfügbar und
/// dauerhaft gespeichert.
library;

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AiModel {
  grok('GROK 4.3'),
  opus('OPUS 5.5');

  const AiModel(this.label);

  final String label;
}

/// Passwort für OPUS: "147" plus Tag im Monat (lokale Zeit), zweistellig.
String opusPassword(DateTime now) => '147${now.day.toString().padLeft(2, '0')}';

bool isOpusPassword(String input, DateTime now) =>
    input.trim() == opusPassword(now);

abstract interface class ModelStore {
  Future<AiModel?> load();

  Future<void> save(AiModel model);
}

/// Nur für die Laufzeit der App (Tests).
final class InMemoryModelStore implements ModelStore {
  InMemoryModelStore([this._model]);

  AiModel? _model;

  @override
  Future<AiModel?> load() async => _model;

  @override
  Future<void> save(AiModel model) async => _model = model;
}

/// Dauerhaft in den SharedPreferences.
final class SharedPrefsModelStore implements ModelStore {
  static const key = 'selected_ai_model';

  @override
  Future<AiModel?> load() async {
    final raw = (await SharedPreferences.getInstance()).getString(key);
    for (final m in AiModel.values) {
      if (m.name == raw) return m;
    }
    return null;
  }

  @override
  Future<void> save(AiModel model) async =>
      (await SharedPreferences.getInstance()).setString(key, model.name);
}

/// Aktuelle Wahl (`null` = noch nie gewählt). Später lesen Features sie über
/// [ModelScope.of].
final class ModelSelection extends ValueNotifier<AiModel?> {
  ModelSelection(this._store) : super(null);

  final ModelStore _store;

  Future<void> load() async {
    final stored = await _store.load();
    if (stored != null) value = stored;
  }

  Future<void> choose(AiModel model) async {
    value = model;
    await _store.save(model);
  }
}

class ModelScope extends InheritedNotifier<ModelSelection> {
  const ModelScope({
    super.key,
    required ModelSelection selection,
    required super.child,
  }) : super(notifier: selection);

  static ModelSelection of(BuildContext context) => maybeOf(context)!;

  /// `null` außerhalb eines [ModelScope].
  static ModelSelection? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ModelScope>()?.notifier;
}
