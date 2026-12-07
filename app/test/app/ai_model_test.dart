import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xflow_ai/src/app/ai_model.dart';

void main() {
  group('opusPassword', () {
    test('ist 147 plus Tag im Monat, zweistellig', () {
      expect(opusPassword(DateTime(2026, 12, 7)), '14707');
      expect(opusPassword(DateTime(2026, 12, 25)), '14725');
      expect(opusPassword(DateTime(2027, 1, 1, 23, 59)), '14701');
    });

    test('isOpusPassword prüft exakt', () {
      final now = DateTime(2026, 12, 7, 22, 15);
      expect(isOpusPassword('14707', now), isTrue);
      expect(isOpusPassword(' 14707 ', now), isTrue);
      expect(isOpusPassword('1477', now), isFalse);
      expect(isOpusPassword('14708', now), isFalse);
      expect(isOpusPassword('', now), isFalse);
      expect(isOpusPassword('147070', now), isFalse);
    });
  });

  test('Anzeigenamen der Modelle', () {
    expect(AiModel.grok.label, 'GROK 4.3');
    expect(AiModel.opus.label, 'OPUS 5.5');
  });

  group('ModelSelection', () {
    test('lädt die gespeicherte Wahl und speichert neue', () async {
      final store = InMemoryModelStore(AiModel.opus);
      final selection = ModelSelection(store);
      expect(selection.value, isNull);
      await selection.load();
      expect(selection.value, AiModel.opus);

      await selection.choose(AiModel.grok);
      expect(selection.value, AiModel.grok);
      expect(await store.load(), AiModel.grok);
    });
  });

  group('SharedPrefsModelStore', () {
    test('übersteht einen Neustart', () async {
      SharedPreferences.setMockInitialValues({});
      expect(await SharedPrefsModelStore().load(), isNull);
      await SharedPrefsModelStore().save(AiModel.opus);
      expect(await SharedPrefsModelStore().load(), AiModel.opus);
      await SharedPrefsModelStore().save(AiModel.grok);
      expect(await SharedPrefsModelStore().load(), AiModel.grok);
    });

    test('unbekannter Wert gilt als keine Wahl', () async {
      SharedPreferences.setMockInitialValues({
        SharedPrefsModelStore.key: 'gpt',
      });
      expect(await SharedPrefsModelStore().load(), isNull);
    });
  });
}
