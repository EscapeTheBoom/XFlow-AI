import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'strings.dart';

/// Permanenter Kopf über allen Bildschirmen: Schriftzug mit weiter Laufweite,
/// darunter eine Haarlinie in den Spielfarben.
class AppHeader extends StatelessWidget {
  const AppHeader({super.key, this.animateStripe = true});

  final bool animateStripe;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return Container(
      key: const Key('app-header'),
      width: double.infinity,
      color: AppTheme.ink,
      padding: EdgeInsets.only(top: top),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Text(
              Strings.appTitle,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                color: AppTheme.bone,
                fontSize: 26,
                letterSpacing: 5,
              ),
            ),
          ),
          RunningStripe(
            key: const Key('header-stripe'),
            animate: animateStripe,
          ),
        ],
      ),
    );
  }
}

/// Setzt [AppHeader] über [child]; [child] bekommt keinen oberen Rand mehr.
class WithAppHeader extends StatelessWidget {
  const WithAppHeader({
    super.key,
    required this.child,
    this.animateStripe = true,
  });

  final Widget child;
  final bool animateStripe;

  @override
  Widget build(BuildContext context) => Material(
    color: AppTheme.ink,
    child: Column(
      children: [
        AppHeader(animateStripe: animateStripe),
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
