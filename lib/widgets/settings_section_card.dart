import 'package:flutter/material.dart';

import '../utils/app_theme.dart';
import 'app_list_row.dart';
import 'section_header.dart';

/// Groupe de réglages (Profil / Paramètres) : un [SectionHeader] facultatif
/// au-dessus d'une carte à filet qui contient les lignes du groupe.
///
/// Les lignes sont séparées par l'appelant avec `Divider(height: 1)`.
class SettingsSectionCard extends StatelessWidget {
  final String? title;
  final List<Widget> children;

  /// Action placée à droite du titre (bouton « Ajouter »…).
  final Widget? action;

  const SettingsSectionCard({
    super.key,
    this.title,
    required this.children,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title != null)
          SectionHeader(
            title!,
            trailing: action,
            padding: const EdgeInsets.only(
              top: AppSpacing.sm,
              bottom: AppSpacing.sm,
            ),
          ),
        // Carte à filet, sans ombre : le style vient du thème (`cardTheme`).
        Card(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: children,
          ),
        ),
      ],
    );
  }
}

/// Ligne de réglage : un [AppListRow] réglé pour les écrans de paramètres
/// (titre sur deux lignes, description entière, sous-entrée alignée).
///
/// - [enabled] atténue la ligne et neutralise ses appuis ;
/// - [indent] aligne une sous-entrée sans icône sur le texte de la ligne du
///   dessus ;
/// - [SettingsRow.toggle] pose un interrupteur et bascule à l'appui sur toute
///   la ligne.
class SettingsRow extends StatelessWidget {
  /// Largeur de la pastille d'icône, identique à celle d'`AppListRow`.
  static const double _leadingSize = 40;

  /// Retrait du texte d'une ligne par rapport au bord de la carte : sert à
  /// aligner une note sous une sous-entrée.
  static const double textIndent =
      AppSpacing.lg + _leadingSize + AppSpacing.md;

  final IconData? icon;

  /// Couleur de l'icône et de sa pastille ; par défaut l'accent du thème.
  final Color? iconColor;
  final String title;
  final String? description;
  final Widget? trailing;
  final VoidCallback? onTap;

  /// Affiche le chevron quand la ligne est cliquable sans [trailing].
  final bool showChevron;

  /// Ligne atténuée et inerte quand `false`.
  final bool enabled;

  /// Sans [icon], réserve la place de la pastille pour aligner le texte sur
  /// celui de la ligne parente.
  final bool indent;

  const SettingsRow({
    super.key,
    this.icon,
    this.iconColor,
    required this.title,
    this.description,
    this.trailing,
    this.onTap,
    this.showChevron = true,
    this.enabled = true,
    this.indent = false,
  });

  /// Ligne à interrupteur : un appui n'importe où sur la ligne bascule la
  /// valeur, comme le faisait `SwitchListTile`. [onChanged] `null` neutralise
  /// l'interrupteur.
  SettingsRow.toggle({
    super.key,
    this.icon,
    this.iconColor,
    required this.title,
    this.description,
    required bool value,
    required ValueChanged<bool>? onChanged,
  })  : trailing = Switch(value: value, onChanged: onChanged),
        onTap = onChanged == null ? null : (() => onChanged(!value)),
        showChevron = false,
        enabled = true,
        indent = false;

  @override
  Widget build(BuildContext context) {
    return AppListRow(
      icon: icon,
      iconColor: iconColor,
      leading: icon == null && indent
          ? const SizedBox(width: _leadingSize)
          : null,
      title: title,
      titleMaxLines: 2,
      subtitle: description,
      subtitleMaxLines: null,
      trailing: trailing,
      onTap: onTap,
      showChevron: showChevron,
      enabled: enabled,
    );
  }
}
