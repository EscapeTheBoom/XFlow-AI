// Die App läuft nur im Hochformat.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xflow_ai/main.dart';

String _read(String path) =>
    File(path).readAsStringSync().replaceAll('\r\n', '\n');

List<String> _plistArray(String plist, String key) {
  final match = RegExp(
    '<key>${RegExp.escape(key)}</key>\\s*<array>(.*?)</array>',
    dotAll: true,
  ).firstMatch(plist);
  if (match == null) return const [];
  return RegExp('<string>([^<]*)</string>')
      .allMatches(match.group(1)!)
      .map((m) => m.group(1)!)
      .toList();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('iPhone: nur Hochformat', () {
    final plist = _read('ios/Runner/Info.plist');
    expect(_plistArray(plist, 'UISupportedInterfaceOrientations'), [
      'UIInterfaceOrientationPortrait',
    ]);
  });

  test('iPad: Hochformat und Vollbild (sonst lehnt der App Store ab)', () {
    final plist = _read('ios/Runner/Info.plist');
    final ipad = _plistArray(plist, 'UISupportedInterfaceOrientations~ipad');
    expect(ipad, isNotEmpty);
    expect(ipad.every((o) => o.contains('Portrait')), isTrue);
    expect(
      RegExp(r'<key>UIRequiresFullScreen</key>\s*<true/>').hasMatch(plist),
      isTrue,
    );
  });

  test('Android: Activity im Hochformat', () {
    final manifest = _read('android/app/src/main/AndroidManifest.xml');
    expect(manifest, contains('android:screenOrientation="portrait"'));
  });

  test('Web-Manifest: Hochformat', () {
    final manifest =
        jsonDecode(_read('web/manifest.json')) as Map<String, Object?>;
    expect(manifest['orientation'], 'portrait-primary');
  });

  test('beim Start wird Hochformat angefordert', () async {
    final calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          calls.add(call);
          return null;
        });
    await lockPortrait();
    expect(
      calls.where((c) => c.method == 'SystemChrome.setPreferredOrientations'),
      [
        isA<MethodCall>().having((c) => c.arguments, 'arguments', [
          'DeviceOrientation.portraitUp',
        ]),
      ],
    );
  });
}
