import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/security_provider.dart';
import '../screens/lock_screen.dart';

/// Écran de verrouillage posé par-dessus tout ce qui est ouvert.
///
/// Remplacer l'accueil ne suffit pas : une fiche ou un formulaire ouvert
/// par-dessus resterait visible. Le recouvrir, plutôt que le fermer, garde la
/// saisie en cours, notamment au retour d'un code USSD composé dans
/// l'application Téléphone.
class LockCover extends StatefulWidget {
  const LockCover({super.key});

  /// Recouvre la pile de [navigator] jusqu'au déverrouillage.
  static Future<void> show(NavigatorState navigator) => navigator.push<void>(
        PageRouteBuilder<void>(
          // Sans animation : rien ne doit transparaître au retour dans l'app.
          transitionDuration: Duration.zero,
          reverseTransitionDuration: Duration.zero,
          pageBuilder: (_, _, _) => const LockCover(),
        ),
      );

  @override
  State<LockCover> createState() => _LockCoverState();
}

class _LockCoverState extends State<LockCover> {
  bool _closing = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final security = context.watch<SecurityProvider>();
    final route = ModalRoute.of(context);
    final open = !security.isAppLockEnabled || security.isAppUnlocked;
    if (!open || _closing || route == null) return;
    _closing = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && route.isActive) Navigator.of(context).removeRoute(route);
    });
  }

  @override
  Widget build(BuildContext context) =>
      const PopScope(canPop: false, child: LockScreen());
}
