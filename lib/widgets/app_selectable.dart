import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Rend son contenu sélectionnable à la souris sur le web (montants,
/// références, codes), comme le texte d'une page.
///
/// Sur mobile, renvoie [child] tel quel : rien ne change. À ne pas poser dans
/// un élément cliquable — la sélection y prendrait le clic ; [isInsideTappable]
/// sert à le vérifier. À réserver aux valeurs qu'on copie vraiment : chaque
/// zone coûte un élément HTML au navigateur.
class AppSelectable extends StatefulWidget {
  const AppSelectable({super.key, required this.child, this.enabled});

  final Widget child;

  /// `null` : actif sur le web seulement.
  final bool? enabled;

  /// Force l'état dans les tests (`null` : suit la plateforme).
  @visibleForTesting
  static bool? debugOverride;

  /// La sélection de texte est-elle active sur cette plateforme ?
  static bool get active => debugOverride ?? kIsWeb;

  /// `true` si [context] est sous un élément qui réagit au clic (bouton,
  /// ligne, carte cliquable) ou déjà dans une zone sélectionnable.
  static bool isInsideTappable(BuildContext context) {
    var found = false;
    context.visitAncestorElements((element) {
      final widget = element.widget;
      if (widget is InkResponse &&
          (widget.onTap != null || widget.onLongPress != null)) {
        found = true;
      } else if (widget is GestureDetector &&
          (widget.onTap != null || widget.onLongPress != null)) {
        found = true;
      } else if (widget is SelectionArea) {
        found = true;
      }
      return !found;
    });
    return found;
  }

  @override
  State<AppSelectable> createState() => _AppSelectableState();
}

class _AppSelectableState extends State<AppSelectable> {
  // Hors de l'ordre de tabulation : la zone ne doit pas devenir un arrêt de
  // la touche Tab entre deux boutons.
  final FocusNode _focusNode = FocusNode(
    skipTraversal: true,
    debugLabel: 'AppSelectable',
  );

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!(widget.enabled ?? AppSelectable.active)) return widget.child;
    // Sur le web, Flutter pose dans chaque zone sélectionnable un élément HTML
    // (menu contextuel du navigateur) qui prend lui aussi le focus : tout le
    // sous-arbre est retiré de l'ordre de tabulation.
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      descendantsAreTraversable: false,
      child: SelectionArea(focusNode: _focusNode, child: widget.child),
    );
  }
}
