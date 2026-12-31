import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Écran d'attente du démarrage (lecture de la session).
///
/// Sur le web, il reprend trait pour trait l'écran d'attente HTML de
/// `web/index.html` (même logo de 96 px de haut, barre de 120 px, mêmes couleurs) : quand
/// Flutter prend le relais du HTML, rien ne bouge à l'écran. Toute retouche
/// ici doit être reportée dans `web/index.html`, et inversement.
///
/// Sur mobile, l'écran de lancement natif couvre déjà ce moment : on garde la
/// roue de chargement d'origine.
class AppLoadingScreen extends StatelessWidget {
  const AppLoadingScreen({super.key, this.webStyle = kIsWeb});

  final bool webStyle;

  @override
  Widget build(BuildContext context) {
    if (!webStyle) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              'assets/images/logo.png',
              height: 96,
              excludeFromSemantics: true,
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: 120,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(2),
                child: LinearProgressIndicator(
                  minHeight: 4,
                  color: scheme.primary,
                  backgroundColor: scheme.primary.withValues(alpha: 0.2),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
