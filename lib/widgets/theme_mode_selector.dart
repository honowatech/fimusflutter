import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:monitrack/l10n/app_localizations.dart';

import '../providers/theme_provider.dart';
import '../utils/app_theme.dart';
import 'app_icons.dart';

/// Sélecteur du mode d'affichage (système / clair / sombre).
///
/// Autonome : il lit et écrit lui-même [ThemeProvider], il suffit donc de
/// l'insérer tel quel dans une section de l'écran Profil.
class ThemeModeSelector extends StatelessWidget {
  const ThemeModeSelector({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final options = <ThemeMode, ({IconData icon, String label})>{
      ThemeMode.system: (
        icon: AppIcons.autoMode,
        label: l10n.themeModeSystem,
      ),
      ThemeMode.light: (
        icon: AppIcons.lightMode,
        label: l10n.themeModeLight,
      ),
      ThemeMode.dark: (
        icon: AppIcons.darkMode,
        label: l10n.themeModeDark,
      ),
    };

    return Consumer<ThemeProvider>(
      builder: (context, themeProvider, _) {
        final current = themeProvider.themeMode;

        return Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.lg,
            AppSpacing.lg,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    AppIcons.appearance,
                    size: 20,
                    color: colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      l10n.displayMode,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                l10n.displayModeSubtitle,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              // `SegmentedButton` gère seul les états sélectionné / pressé et
              // reste lisible dans les deux thèmes (jetons secondaryContainer).
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<ThemeMode>(
                  segments: [
                    for (final entry in options.entries)
                      ButtonSegment<ThemeMode>(
                        value: entry.key,
                        icon: Icon(entry.value.icon),
                        label: Text(
                          entry.value.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        tooltip: entry.value.label,
                      ),
                  ],
                  selected: <ThemeMode>{current},
                  showSelectedIcon: false,
                  onSelectionChanged: (selection) {
                    if (selection.isEmpty) return;
                    themeProvider.setThemeMode(selection.first);
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
