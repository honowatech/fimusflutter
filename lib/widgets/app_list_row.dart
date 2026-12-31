import 'package:flutter/material.dart';

import '../utils/app_theme.dart';
import 'app_icons.dart';
import 'app_selectable.dart';

/// Ligne de liste maison (historiques, réglages) : pastille d'icône, titre,
/// sous-titre optionnel et zone de droite libre (montant, interrupteur…).
///
/// Remplace `ListTile` : hauteur et marges fixées par les jetons, surbrillance
/// au survol sur web, chevron automatique quand la ligne est cliquable et
/// qu'aucun [trailing] n'est fourni.
class AppListRow extends StatelessWidget {
  final IconData? icon;

  /// Couleur de l'icône et de sa pastille ; par défaut l'accent du thème.
  final Color? iconColor;

  /// Remplace la pastille d'icône (avatar, photo…).
  final Widget? leading;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// Affiche le chevron quand la ligne est cliquable sans [trailing].
  final bool showChevron;

  /// Titre en rouge (suppression, déconnexion).
  final bool destructive;

  /// Marges internes ; par défaut celles d'une ligne de liste pleine largeur.
  /// Passer des marges horizontales nulles pour une ligne posée dans une carte
  /// qui a déjà les siennes.
  final EdgeInsetsGeometry padding;

  /// Widget libre sous le sous-titre (puces, barre de progression…).
  final Widget? footer;

  /// Nombre de lignes du titre avant troncature (1 par défaut).
  final int titleMaxLines;

  /// Nombre de lignes du sous-titre avant troncature (2 par défaut) ; `null`
  /// l'affiche en entier (description d'un réglage).
  final int? subtitleMaxLines;

  /// Widget posé juste après le titre, sur la même ligne (badge, étiquette).
  final Widget? titleTrailing;

  /// `false` atténue la ligne et neutralise ses appuis.
  final bool enabled;

  /// Rend titre et sous-titre sélectionnables à la souris sur le web, pour
  /// une ligne qui affiche une valeur à copier (identifiant, référence,
  /// code). Sans effet sur une ligne cliquable ni sur mobile.
  final bool selectable;

  const AppListRow({
    super.key,
    this.icon,
    this.iconColor,
    this.leading,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.onLongPress,
    this.showChevron = true,
    this.destructive = false,
    this.padding = const EdgeInsets.symmetric(
      horizontal: AppSpacing.lg,
      vertical: AppSpacing.md,
    ),
    this.footer,
    this.titleMaxLines = 1,
    this.subtitleMaxLines = 2,
    this.titleTrailing,
    this.enabled = true,
    this.selectable = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tint = destructive ? scheme.error : (iconColor ?? scheme.primary);

    Widget? lead = leading;
    if (lead == null && icon != null) {
      lead = Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: tint.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Icon(icon, size: 20, color: tint),
      );
    }

    Widget? trail = trailing;
    if (trail == null && onTap != null && showChevron && enabled) {
      trail = Icon(AppIcons.chevron, size: 20, color: scheme.onSurfaceVariant);
    }

    final Widget textColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Flexible(
              child: Text(
                title,
                maxLines: titleMaxLines,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyLarge?.copyWith(
                  fontWeight: FontWeight.w500,
                  color: destructive ? scheme.error : scheme.onSurface,
                ),
              ),
            ),
            if (titleTrailing != null) ...[
              const SizedBox(width: AppSpacing.sm),
              titleTrailing!,
            ],
          ],
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 2),
          Text(
            subtitle!,
            maxLines: subtitleMaxLines,
            overflow: subtitleMaxLines == null ? null : TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
        if (footer != null) ...[const SizedBox(height: AppSpacing.xs), footer!],
      ],
    );
    // Texte sélectionnable à la souris sur le web (identifiant, référence,
    // code à copier). Une ligne cliquable garde son clic.
    final canSelect = selectable &&
        enabled &&
        onTap == null &&
        onLongPress == null &&
        AppSelectable.active &&
        !AppSelectable.isInsideTappable(context);
    final texts = canSelect
        ? AppSelectable(enabled: true, child: textColumn)
        : textColumn;

    final row = Padding(
      padding: padding,
      child: Row(
        children: [
          if (lead != null) ...[lead, const SizedBox(width: AppSpacing.md)],
          Expanded(child: texts),
          if (trail != null) ...[
            const SizedBox(width: AppSpacing.md),
            // Un montant long en grande police ne doit ni pousser la ligne
            // hors de l'écran ni écraser le titre : il est borné, et tronqué
            // au besoin.
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.sizeOf(context).width * 0.5,
              ),
              child: trail,
            ),
          ],
        ],
      ),
    );

    if (!enabled) return Opacity(opacity: 0.5, child: row);
    if (onTap == null && onLongPress == null) return row;
    return InkWell(onTap: onTap, onLongPress: onLongPress, child: row);
  }
}
