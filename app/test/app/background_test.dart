import 'package:flutter_test/flutter_test.dart';
import 'package:xflow_ai/src/app/analysis.dart';

void main() {
  test('Native: Aufgabe läuft in eigenem Isolate', () async {
    var touched = false;
    final result = await runInBackground(() {
      touched = true;
      return 42;
    }, onWeb: false);
    expect(result, 42);
    // Das Isolate arbeitet auf einer Kopie, hier ändert sich nichts.
    expect(touched, isFalse);
  });

  test('Web: ohne Isolate direkt im Hauptthread', () async {
    var touched = false;
    final result = await runInBackground(() {
      touched = true;
      return 42;
    }, onWeb: true);
    expect(result, 42);
    expect(touched, isTrue);
  });

  test('in Tests (VM) ist der Standard nativ', () {
    expect(isWeb, isFalse);
  });
}
