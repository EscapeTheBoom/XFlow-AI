/// Steinfarben über Scans hinweg: fehlt einem Brett eine Farbe, kommt sie aus
/// dem letzten Scan desselben Tages.
library;

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../solver/solver.dart' show size;
import '../vision/color.dart';

/// Ergänzt die erkannten Farben [detected] (Index = Farbwert im Grid) auf
/// [size] Einträge. Fehlende Farben sind die Farben aus [previous], die keiner
/// erkannten Farbe entsprechen; ohne solche bleiben sie `null` (unbekannt).
List<RgbColor?> completePalette(
  List<RgbColor> detected,
  List<RgbColor?>? previous,
) {
  final missing = size - detected.length;
  if (missing <= 0) return [...detected.take(size)];
  final known = [for (final c in previous ?? const <RgbColor?>[]) ?c];
  // Jede erkannte Farbe der ähnlichsten früheren zuordnen (paarweise
  // verschieden, minimale Summe der Abstände); übrig bleiben die fehlenden.
  var bestCost = double.infinity;
  var bestUsed = <int>{};
  void search(int i, Set<int> used, double cost) {
    if (cost >= bestCost) return;
    if (i == detected.length || used.length == known.length) {
      bestCost = cost;
      bestUsed = {...used};
      return;
    }
    for (var k = 0; k < known.length; k++) {
      if (used.contains(k)) continue;
      search(i + 1, {...used, k}, cost + _distance(detected[i], known[k]));
    }
  }

  search(0, {}, 0);
  final leftover = [
    for (var k = 0; k < known.length; k++)
      if (!bestUsed.contains(k)) known[k],
  ];
  return [
    ...detected,
    for (var i = 0; i < missing; i++) i < leftover.length ? leftover[i] : null,
  ];
}

double _distance(RgbColor a, RgbColor b) {
  final dr = a.$1 - b.$1, dg = a.$2 - b.$2, db = a.$3 - b.$3;
  return (dr * dr + dg * dg + db * db).toDouble();
}

/// Merkt sich die Farben des letzten erfolgreichen Scans mit seinem Tag.
abstract interface class PaletteStore {
  /// Farben des letzten Scans am Kalendertag von [day], sonst `null`.
  Future<List<RgbColor?>?> loadForDay(DateTime day);

  Future<void> save(List<RgbColor?> palette, DateTime at);
}

String _dayOf(DateTime t) =>
    '${t.year.toString().padLeft(4, '0')}-'
    '${t.month.toString().padLeft(2, '0')}-'
    '${t.day.toString().padLeft(2, '0')}';

/// Nur für die Laufzeit der App (Tests, Fallback).
final class InMemoryPaletteStore implements PaletteStore {
  String? _day;
  List<RgbColor?>? _palette;

  @override
  Future<List<RgbColor?>?> loadForDay(DateTime day) async =>
      _day == _dayOf(day) ? _palette : null;

  @override
  Future<void> save(List<RgbColor?> palette, DateTime at) async {
    _day = _dayOf(at);
    _palette = [...palette];
  }
}

/// Dauerhaft in den SharedPreferences (übersteht einen Neustart der App).
final class SharedPrefsPaletteStore implements PaletteStore {
  static const key = 'last_scan_palette';

  @override
  Future<List<RgbColor?>?> loadForDay(DateTime day) async {
    final raw = (await SharedPreferences.getInstance()).getString(key);
    if (raw == null) return null;
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      if (json['day'] != _dayOf(day)) return null;
      return [
        for (final c in json['colors'] as List<dynamic>)
          c == null
              ? null
              : ((c as List<dynamic>)[0] as int, c[1] as int, c[2] as int),
      ];
    } on Object {
      return null;
    }
  }

  @override
  Future<void> save(List<RgbColor?> palette, DateTime at) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      key,
      jsonEncode({
        'day': _dayOf(at),
        'colors': [
          for (final c in palette) c == null ? null : [c.$1, c.$2, c.$3],
        ],
      }),
    );
  }
}
