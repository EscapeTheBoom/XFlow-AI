// Prüft die iOS-Projektdateien, die der Cloud-Build (codemagic.yaml) und
// TestFlight voraussetzen. Ohne Mac gibt es keinen lokalen Xcode-Build, der
// solche Fehler früh zeigen würde – jeder Fehlversuch kostet sonst einen
// kompletten CI-Lauf auf macOS.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Bundle-ID nach dem Schema der übrigen Apps (`com.dimjon.<app>`). Muss mit
/// `ios_signing.bundle_identifier` in codemagic.yaml und der App-ID im
/// Apple-Developer-Portal übereinstimmen.
const bundleId = 'com.dimjon.XFlowAI';

String _read(String path) {
  final file = File(path);
  return file.existsSync() ? file.readAsStringSync() : '';
}

/// Wert eines `<key>` im Info.plist (nächstes `<string>`-, `<true/>`- oder
/// `<false/>`-Element), `null` wenn der Schlüssel fehlt.
String? _plistValue(String plist, String key) {
  final match = RegExp(
    '<key>${RegExp.escape(key)}</key>\\s*(<string>([^<]*)</string>|<(true|false)/>)',
  ).firstMatch(plist);
  if (match == null) return null;
  return match.group(2) ?? match.group(3);
}

void main() {
  group('iOS-Konfiguration für TestFlight', () {
    late String plist;
    late String pbxproj;
    late String codemagic;

    setUpAll(() {
      plist = _read('ios/Runner/Info.plist');
      pbxproj = _read('ios/Runner.xcodeproj/project.pbxproj');
      codemagic = _read('../codemagic.yaml');
    });

    test(
      'Runner nutzt die Bundle-ID $bundleId in allen Build-Konfigurationen',
      () {
        final ids = RegExp(r'PRODUCT_BUNDLE_IDENTIFIER = ([^;]+);')
            .allMatches(pbxproj)
            .map((m) => m.group(1)!)
            .toList();
        expect(ids, isNotEmpty);
        final runner = ids.where((id) => !id.endsWith('.RunnerTests')).toList();
        expect(runner, hasLength(3), reason: 'Debug, Release, Profile');
        expect(runner, everyElement(bundleId));
        expect(
          ids.where((id) => id.endsWith('.RunnerTests')),
          everyElement('$bundleId.RunnerTests'),
        );
      },
    );

    test('codemagic.yaml signiert dieselbe Bundle-ID', () {
      expect(codemagic, contains('bundle_identifier: $bundleId'));
    });

    test('Kamera-Begründung ist gesetzt (sonst beendet iOS die App)', () {
      final text = _plistValue(plist, 'NSCameraUsageDescription');
      expect(text, isNotNull);
      expect(text!.trim(), isNotEmpty);
    });

    test(
      'Exportkontrolle ist beantwortet, damit TestFlight-Builds nicht hängen',
      () {
        expect(_plistValue(plist, 'ITSAppUsesNonExemptEncryption'), 'false');
      },
    );

    test('Anzeigename auf dem Homescreen ist "X:Flow AI"', () {
      expect(_plistValue(plist, 'CFBundleDisplayName'), 'X:Flow AI');
    });
  });
}
