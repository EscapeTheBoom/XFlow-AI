import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'ai_model.dart';
import 'app_theme.dart';
import 'symbols.dart';
import 'strings.dart';

/// Großer Titel und Wahl zwischen GROK (direkt) und OPUS (mit Passwort).
class StartScreen extends StatelessWidget {
  const StartScreen({
    super.key,
    required this.onChosen,
    required this.now,
    required this.openUrl,
  });

  static final footerLink = Uri.parse('https://www.x-flow.info');

  /// Wird nach gültiger Wahl aufgerufen (Modell ist dann schon gespeichert).
  final VoidCallback onChosen;
  final DateTime Function() now;
  final Future<void> Function(Uri) openUrl;

  Future<void> _choose(BuildContext context, AiModel model) async {
    if (model == AiModel.opus) {
      final input = await showDialog<String>(
        context: context,
        builder: (_) => const _PasswordDialog(),
      );
      if (input == null || !context.mounted) return;
      if (!isOpusPassword(input, now())) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            width: 120,
            content: Icon(
              AppSymbols.lock,
              key: Key('wrong-password'),
              color: Colors.red,
              size: 32,
              semanticLabel: Strings.wrongPassword,
            ),
          ),
        );
        return;
      }
    }
    await ModelScope.of(context).choose(model);
    onChosen();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: AppBackdrop(
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(28, 32, 28, 24),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 380),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            Strings.appTitle,
                            key: Key('start-title'),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: AppTheme.bone,
                              fontSize: 64,
                              height: 1.05,
                              letterSpacing: 1,
                            ),
                          ),
                          const SizedBox(height: 18),
                          const Center(child: BrandStripe()),
                          const SizedBox(height: 56),
                          for (final model in AiModel.values) ...[
                            _ModelCard(
                              key: Key('model-${model.name}'),
                              model: model,
                              onTap: () => _choose(context, model),
                            ),
                            const SizedBox(height: 14),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              InkWell(
                key: const Key('start-footer'),
                onTap: () => openUrl(footerLink),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                  child: SizedBox(
                    width: double.infinity,
                    child: FittedBox(
                      fit: BoxFit.fitWidth,
                      child: Text(
                        Strings.footer,
                        style: TextStyle(
                          color: AppTheme.bone.withValues(alpha: 0.45),
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Große Karte je KI: GROK hell gefüllt (direkter Weg), OPUS dunkel mit
/// Schloss (Passwort).
class _ModelCard extends StatelessWidget {
  const _ModelCard({super.key, required this.model, required this.onTap});

  final AiModel model;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final primary = model == AiModel.grok;
    final fg = primary ? AppTheme.ink : AppTheme.bone;
    return Material(
      color: primary ? AppTheme.bone : AppTheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: primary
            ? BorderSide.none
            : const BorderSide(color: AppTheme.outline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 22, 20, 22),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      model.label,
                      style: TextStyle(
                        color: fg,
                        fontSize: 32,
                        height: 1.1,
                        letterSpacing: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: primary ? AppTheme.ink : AppTheme.surfaceHigh,
                ),
                child: Icon(
                  primary ? Icons.arrow_forward_rounded : AppSymbols.lock,
                  color: primary ? AppTheme.bone : AppTheme.muted,
                  size: 22,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PasswordDialog extends StatefulWidget {
  const _PasswordDialog();

  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

/// PIN-Eingabe mit eigenem Ziffernfeld. Kein Textfeld, weil Safari auf dem
/// iPhone für Flutter-Web-Felder in Dialogen keine Tastatur öffnet. Eine
/// Hardware-Tastatur (Desktop) funktioniert trotzdem.
class _PasswordDialogState extends State<_PasswordDialog> {
  static const _length = 5;

  String _pin = '';

  void _digit(int d) {
    if (_pin.length >= _length) return;
    setState(() => _pin += '$d');
  }

  void _delete() {
    if (_pin.isEmpty) return;
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  void _submit() => Navigator.of(context).pop(_pin);

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final char = event.character;
    if (char != null && char.length == 1 && '0123456789'.contains(char)) {
      _digit(int.parse(char));
      return KeyEventResult.handled;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.backspace) {
      _delete();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      _submit();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) => Focus(
    autofocus: true,
    onKeyEvent: _onKey,
    child: Dialog(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
        // Auf niedrigen Bildschirmen verkleinern statt überlaufen.
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                AppSymbols.lock,
                color: AppTheme.bone,
                size: 44,
                semanticLabel: Strings.passwordTitle,
              ),
              const SizedBox(height: 24),
              _dots(),
              const SizedBox(height: 24),
              _keypad(),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _dots() => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var i = 0; i < _length; i++)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 7),
          child: AnimatedContainer(
            key: Key(i < _pin.length ? 'pin-dot-filled' : 'pin-dot-empty'),
            duration: const Duration(milliseconds: 120),
            width: 14,
            height: 14,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i < _pin.length ? AppTheme.bone : Colors.transparent,
              border: Border.all(color: AppTheme.bone, width: 1.5),
            ),
          ),
        ),
      const SizedBox(width: 4),
      IconButton(
        key: const Key('pin-delete'),
        tooltip: Strings.pinDelete,
        onPressed: _pin.isEmpty ? null : _delete,
        color: AppTheme.muted,
        icon: const Icon(AppSymbols.delete),
      ),
    ],
  );

  Widget _keypad() {
    Widget digit(int d) => _PadKey(
      key: Key('pin-$d'),
      onTap: () => _digit(d),
      child: Text('$d', style: const TextStyle(fontSize: 28)),
    );
    final back = _PadKey(
      key: const Key('password-back'),
      tooltip: Strings.passwordCancel,
      onTap: () => Navigator.of(context).pop(),
      child: const Icon(AppSymbols.back, color: AppTheme.muted),
    );
    final ok = _PadKey(
      key: const Key('password-ok'),
      tooltip: Strings.passwordOk,
      filled: true,
      onTap: _submit,
      child: const Icon(AppSymbols.confirm, size: 30),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final row in const [
          [1, 2, 3],
          [4, 5, 6],
          [7, 8, 9],
        ])
          Row(mainAxisSize: MainAxisSize.min, children: [...row.map(digit)]),
        Row(mainAxisSize: MainAxisSize.min, children: [back, digit(0), ok]),
      ],
    );
  }
}

/// Runde Taste des Ziffernfelds.
class _PadKey extends StatelessWidget {
  const _PadKey({
    super.key,
    required this.onTap,
    required this.child,
    this.tooltip,
    this.filled = false,
  });

  final VoidCallback onTap;
  final Widget child;
  final String? tooltip;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    Widget key = Padding(
      padding: const EdgeInsets.all(6),
      child: Material(
        color: filled ? AppTheme.bone : AppTheme.surfaceHigh,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox.square(
            dimension: 68,
            child: IconTheme.merge(
              data: IconThemeData(color: filled ? AppTheme.ink : AppTheme.bone),
              child: DefaultTextStyle.merge(
                style: const TextStyle(color: AppTheme.bone),
                child: Center(child: child),
              ),
            ),
          ),
        ),
      ),
    );
    if (tooltip != null) key = Tooltip(message: tooltip, child: key);
    return key;
  }
}
