import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'strings.dart';

/// Permanenter Kopf über allen Bildschirmen: Schriftzug mit weiter Laufweite,
/// darunter eine Haarlinie in den Spielfarben.
class AppHeader extends StatelessWidget {
  const AppHeader({super.key});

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
          SizedBox(
            key: const Key('header-stripe'),
            height: 3,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final color in AppTheme.brandStripe)
                  Expanded(child: ColoredBox(color: color)),
              ],
            ),
          ),
        ],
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
    color: AppTheme.ink,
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
