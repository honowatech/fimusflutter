import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../utils/app_theme.dart';

/// Cadre de l'application sur grand écran (web).
///
/// L'application est conçue en colonne, à la largeur d'un téléphone. Dans une
/// fenêtre de navigateur plus large que [breakpoint], le contenu est tenu
/// dans une colonne centrée de [maxWidth] posée sur un fond neutre, au lieu
/// d'être étiré sur toute la largeur. Dialogues, feuilles et messages vivent
/// dans le navigateur, donc dans le cadre.
///
/// Option par défaut de docs/plan-refonte-visuelle.md §1.5 : pas de menu
/// latéral ni de mise en page à deux colonnes.
class WebAppFrame extends StatelessWidget {
  const WebAppFrame({
    super.key,
    required this.child,
    this.enabled = kIsWeb,
  });

  final Widget child;

  /// Actif sur le web seulement par défaut.
  final bool enabled;

  /// Largeur de fenêtre au-delà de laquelle le cadre apparaît.
  static const double breakpoint = 600;

  /// Largeur de la colonne de contenu.
  static const double maxWidth = 480;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    if (!enabled || media.size.width <= breakpoint) return child;
    final scheme = Theme.of(context).colorScheme;
    final isDark = scheme.brightness == Brightness.dark;
    return ColoredBox(
      // Un cran sous le fond de page, pour que la colonne s'en détache.
      color: isDark ? const Color(0xFF08090A) : const Color(0xFFE9ECEE),
      child: Center(
        child: Container(
          width: maxWidth,
          foregroundDecoration: BoxDecoration(
            border: Border.symmetric(
              vertical: BorderSide(color: scheme.outlineVariant),
            ),
          ),
          decoration: BoxDecoration(
            color: Theme.of(context).scaffoldBackgroundColor,
            boxShadow: [
              BoxShadow(color: scheme.cardShadow, blurRadius: 24),
            ],
          ),
          child: ClipRect(
            // Les écrans lisent la largeur d'écran pour se dimensionner :
            // elle doit être celle de la colonne, pas celle de la fenêtre.
            child: MediaQuery(
              data: media.copyWith(size: Size(maxWidth, media.size.height)),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
