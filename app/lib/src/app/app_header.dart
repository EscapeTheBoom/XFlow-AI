import 'package:flutter/material.dart';

import 'strings.dart';

/// Permanenter Kopf über allen Bildschirmen.
class AppHeader extends StatelessWidget {
  const AppHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return Container(
      key: const Key('app-header'),
      width: double.infinity,
      color: Colors.black,
      padding: EdgeInsets.fromLTRB(16, top + 10, 16, 10),
      child: const Text(
        Strings.appTitle,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: Colors.white,
          fontSize: 20,
          fontWeight: FontWeight.w600,
          letterSpacing: 1.2,
        ),
      ),
    );
  }
}

/// Setzt [AppHeader] über [child]; [child] bekommt keinen oberen Rand mehr.
class WithAppHeader extends StatelessWidget {
  const WithAppHeader({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.black,
    child: Column(
      children: [
        const AppHeader(),
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeTop: true,
            child: child,
          ),
        ),
      ],
    ),
  );
}
