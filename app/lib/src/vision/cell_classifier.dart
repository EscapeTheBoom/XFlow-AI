import 'color.dart';

/// Ab dieser Sättigung/Helligkeit zählt ein Pixel als farbig; darunter ist es
/// Teil der schwarzen Mulde (oder ihres Fünfeck-Reliefs).
const int minSaturation = 90;
const int minValue = 70;

/// Unter diesem Anteil farbiger Pixel ist eine Zelle leer.
const double minColoredFraction = 0.3;

/// Ab diesem Anteil farbiger Pixel ist die Belegung voll glaubwürdig.
const double fullColoredFraction = 0.6;

/// Pixel innerhalb dieser Hue-Distanz zum Prototyp „stimmen zu“.
const int hueAgreement = 8;

/// Unterhalb dieser Konfidenz gilt eine Zelle als unsicher.
const double minConfidence = 0.5;

/// Auswertung einer Zelle.
final class CellReading {
  const CellReading({
    required this.color,
    required this.confidence,
    required this.coloredFraction,
    this.hue,
    this.saturation,
    this.value,
    this.outlier = false,
  });

  /// Erkannte Farbe, `null` = leer.
  final StoneColor? color;

  /// 0 (geraten) … 1 (eindeutig).
  final double confidence;

  /// Anteil farbiger Pixel in der Zelle.
  final double coloredFraction;

  /// Median von Farbton/Sättigung/Helligkeit der farbigen Pixel (nur bei Farbe).
  final double? hue;
  final int? saturation;
  final int? value;

  /// Weicht in Sättigung/Helligkeit deutlich von Steinen gleicher Farbe ab.
  final bool outlier;

  bool get isEmpty => color == null;

  /// Soll der Nutzer diese Zelle bestätigen?
  bool get uncertain => outlier || confidence < minConfidence;

  CellReading markOutlier() => CellReading(
    color: color,
    confidence: confidence,
    coloredFraction: coloredFraction,
    hue: hue,
    saturation: saturation,
    value: value,
    outlier: true,
  );

  @override
  String toString() =>
      'CellReading(${color?.name ?? 'leer'}, '
      'konf ${confidence.toStringAsFixed(2)}'
      '${outlier ? ', abweichend' : ''})';
}

/// Klassifiziert die Pixel einer Zelle (am besten nur ihr Inneres).
CellReading classifyCell(List<Hsv> pixels) {
  throw UnimplementedError('classifyCell');
}
