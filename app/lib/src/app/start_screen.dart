import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'ai_model.dart';
import 'app_theme.dart';
import 'strings.dart';

/// Großer Titel und Wahl zwischen GROK (direkt) und OPUS (mit Passwort).
class StartScreen extends StatelessWidget {
  const StartScreen({super.key, required this.onChosen, required this.now});

  /// Wird nach gültiger Wahl aufgerufen (Modell ist dann schon gespeichert).
  final VoidCallback onChosen;
  final DateTime Function() now;

  Future<void> _choose(BuildContext context, AiModel model) async {
    if (model == AiModel.opus) {
      final input = await showDialog<String>(
        context: context,
        builder: (_) => const _PasswordDialog(),
      );
      if (input == null || !context.mounted) return;
      if (!isOpusPassword(input, now())) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text(Strings.wrongPassword)));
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
                          Text(
                            Strings.tagline.toUpperCase(),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: AppTheme.muted,
                              fontSize: 13,
                              letterSpacing: 4,
                            ),
                          ),
                          const SizedBox(height: 10),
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
              Padding(
                key: const Key('start-footer'),
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
                child: Text(
                  Strings.footer,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppTheme.bone.withValues(alpha: 0.38),
                    fontSize: 12,
                    letterSpacing: 0.8,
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
    final hintColor = primary ? const Color(0xFF55585E) : AppTheme.muted;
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
          padding: const EdgeInsets.fromLTRB(24, 18, 20, 18),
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
                        fontSize: 28,
                        height: 1.1,
                        letterSpacing: 1.5,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      primary ? Strings.grokHint : Strings.opusHint,
                      style: TextStyle(
                        color: hintColor,
                        fontSize: 14,
                        letterSpacing: 0.8,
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
                  primary ? Icons.arrow_forward : Icons.lock_outline,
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
    icon: const Icon(Icons.lock_outline, color: AppTheme.muted),
    title: const Text(Strings.passwordTitle),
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
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text(Strings.passwordCancel),
      ),
      FilledButton(onPressed: _submit, child: const Text(Strings.passwordOk)),
    ],
  );
}
