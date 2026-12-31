import 'package:flutter/material.dart';

/// Zone cliquable sans habillage Material (carte de choix, pastille de
/// couleur) : remplace un `GestureDetector(onTap: …)` nu.
///
/// Apporte ce qu'un `GestureDetector` n'a pas sur le web : le curseur main au
/// survol, une place dans l'ordre de tabulation et l'activation par Entrée ou
/// Espace. Sur un écran tactile, rien ne change.
class AppTappable extends StatelessWidget {
  const AppTappable({super.key, required this.onTap, required this.child});

  /// `null` désactive la zone (ni curseur, ni focus).
  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final onTap = this.onTap;
    return FocusableActionDetector(
      enabled: onTap != null,
      mouseCursor:
          onTap != null ? SystemMouseCursors.click : MouseCursor.defer,
      actions: <Type, Action<Intent>>{
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) => onTap?.call(),
        ),
        ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(
          onInvoke: (_) => onTap?.call(),
        ),
      },
      child: GestureDetector(onTap: onTap, child: child),
    );
  }
}
