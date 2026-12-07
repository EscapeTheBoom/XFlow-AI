import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'ai_model.dart';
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
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  Strings.appTitle,
                  key: Key('start-title'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 48,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 48),
                for (final model in AiModel.values) ...[
                  SizedBox(
                    width: 240,
                    height: 56,
                    child: FilledButton(
                      key: Key('model-${model.name}'),
                      onPressed: () => _choose(context, model),
                      child: Text(
                        model.label,
                        style: const TextStyle(fontSize: 20),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
              ],
            ),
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
    title: const Text(Strings.passwordTitle),
    content: TextField(
      key: const Key('opus-password'),
      controller: _controller,
      autofocus: true,
      obscureText: true,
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
