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

class _PasswordDialogState extends State<_PasswordDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() => Navigator.of(context).pop(_controller.text);

  @override
  Widget build(BuildContext context) => AlertDialog(
    icon: const Icon(
      AppSymbols.lock,
      color: AppTheme.bone,
      size: 48,
      semanticLabel: Strings.passwordTitle,
    ),
    actionsAlignment: MainAxisAlignment.spaceBetween,
    actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
    content: TextField(
      key: const Key('opus-password'),
      controller: _controller,
      autofocus: true,
      obscureText: true,
      obscuringCharacter: '•',
      textAlign: TextAlign.center,
      style: const TextStyle(fontSize: 26, letterSpacing: 10),
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      onSubmitted: (_) => _submit(),
    ),
    actions: [
      IconButton(
        key: const Key('password-back'),
        tooltip: Strings.passwordCancel,
        onPressed: () => Navigator.of(context).pop(),
        color: AppTheme.muted,
        iconSize: 28,
        icon: const Icon(AppSymbols.back),
      ),
      IconButton.filled(
        key: const Key('password-ok'),
        tooltip: Strings.passwordOk,
        onPressed: _submit,
        style: IconButton.styleFrom(
          backgroundColor: AppTheme.bone,
          foregroundColor: AppTheme.ink,
          fixedSize: const Size.square(56),
        ),
        iconSize: 30,
        icon: const Icon(AppSymbols.confirm),
      ),
    ],
  );
}
