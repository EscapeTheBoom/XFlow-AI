import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Farben, Schrift und Komponentenstile der App: dunkles Graphit, Knochenweiß
/// als Akzent, die vier Spielfarben nur als Markenstreifen. So bleiben die
/// Farben der Steine auf dem Brett das Bunteste auf dem Bildschirm.
abstract final class AppTheme {
  static const fontFamily = 'FjallaOne';
  static const fontAsset = 'assets/fonts/FjallaOne-Regular.ttf';
  static const _licenseAsset = 'assets/fonts/OFL.txt';

  static const ink = Color(0xFF0A0B0D);
  static const surface = Color(0xFF15171B);
  static const surfaceHigh = Color(0xFF1F2228);
  static const outline = Color(0xFF2E323A);
  static const bone = Color(0xFFF2EFE8);
  static const muted = Color(0xFF8C919A);

  /// Markenstreifen in den Spielfarben (nur Dekor, keine Spiellogik).
  static const brandStripe = [
    Color(0xFFE5383B),
    Color(0xFFFF8A1F),
    Color(0xFFA3E635),
    Color(0xFF22D3EE),
  ];

  /// Fjalla One gibt es nur in Regular; fette Gewichte würden synthetisch
  /// verzerrt, daher überall w400 und Wirkung über Größe und Laufweite.
  static ThemeData dark() {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: bone,
          brightness: Brightness.dark,
        ).copyWith(
          primary: bone,
          onPrimary: ink,
          surface: surface,
          onSurface: bone,
          surfaceContainerHighest: surfaceHigh,
          outline: outline,
          error: const Color(0xFFFF4D4F),
        );
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: fontFamily,
      scaffoldBackgroundColor: ink,
      canvasColor: ink,
    );
    final text = base.textTheme.apply(
      fontFamily: fontFamily,
      bodyColor: bone,
      displayColor: bone,
    );
    const pill = StadiumBorder();
    return base.copyWith(
      textTheme: text,
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: bone,
          foregroundColor: ink,
          shape: pill,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontSize: 16,
            letterSpacing: 1.5,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: muted,
          shape: pill,
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontSize: 16,
            letterSpacing: 1.5,
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(28),
          side: const BorderSide(color: outline),
        ),
        titleTextStyle: const TextStyle(
          fontFamily: fontFamily,
          fontSize: 24,
          letterSpacing: 1,
          color: bone,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: ink,
        contentPadding: const EdgeInsets.symmetric(vertical: 18),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: bone, width: 1.5),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: surfaceHigh,
        contentTextStyle: const TextStyle(
          fontFamily: fontFamily,
          fontSize: 16,
          letterSpacing: 0.5,
          color: bone,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: outline),
        ),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: bone),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: surfaceHigh,
          borderRadius: BorderRadius.circular(8),
        ),
        textStyle: const TextStyle(fontFamily: fontFamily, color: bone),
      ),
    );
  }

  /// Fjalla One steht unter der SIL Open Font License; sie erscheint damit im
  /// Lizenzverzeichnis der App.
  static void registerFontLicense() {
    LicenseRegistry.addLicense(() async* {
      final text = await rootBundle.loadString(_licenseAsset);
      yield LicenseEntryWithLineBreaks(const ['Fjalla One'], text);
    });
  }
}

/// Dezenter Verlauf von oben, damit Flächen nicht flach schwarz wirken.
class AppBackdrop extends StatelessWidget {
  const AppBackdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      gradient: RadialGradient(
        center: Alignment(0, -1.1),
        radius: 1.4,
        colors: [Color(0xFF1C1F25), AppTheme.ink],
      ),
    ),
    child: child,
  );
}

/// Vier kurze Balken in den Spielfarben.
class BrandStripe extends StatelessWidget {
  const BrandStripe({super.key, this.width = 96, this.height = 3});

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    height: height,
    child: Row(
      children: [
        for (final (i, color) in AppTheme.brandStripe.indexed) ...[
          if (i > 0) SizedBox(width: height),
          Expanded(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(height),
              ),
            ),
          ),
        ],
      ],
    ),
  );
}

/// Farblinie in den Spielfarben, die langsam und endlos nach rechts wandert.
/// Steht still, wenn [animate] aus ist oder das System Bewegung reduziert.
class RunningStripe extends StatefulWidget {
  const RunningStripe({super.key, this.height = 3, this.animate = true});

  final double height;
  final bool animate;

  @override
  State<RunningStripe> createState() => _RunningStripeState();
}

class _RunningStripeState extends State<RunningStripe>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: StripePainter.period,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(RunningStripe oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    final run = widget.animate && !MediaQuery.disableAnimationsOf(context);
    if (run && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!run && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: widget.height,
    width: double.infinity,
    child: AnimatedBuilder(
      animation: _controller,
      builder: (context, _) =>
          CustomPaint(painter: StripePainter(phase: _controller.value)),
    ),
  );
}

/// Malt die vier Farben als gleich breite Abschnitte, um [phase] (0–1 der
/// Breite) verschoben und nahtlos umlaufend.
class StripePainter extends CustomPainter {
  const StripePainter({required this.phase});

  /// Dauer eines vollen Umlaufs.
  static const period = Duration(seconds: 12);

  final double phase;

  @override
  void paint(Canvas canvas, Size size) {
    final colors = AppTheme.brandStripe;
    final segment = size.width / colors.length;
    final shift = phase * size.width;
    final paint = Paint();
    for (var k = 0; k < colors.length * 2; k++) {
      final x = (k - colors.length) * segment + shift;
      paint.color = colors[k % colors.length];
      // +0.5 gegen Haarrisse zwischen den Abschnitten.
      canvas.drawRect(Rect.fromLTWH(x, 0, segment + 0.5, size.height), paint);
    }
  }

  @override
  bool shouldRepaint(StripePainter oldDelegate) => oldDelegate.phase != phase;
}
