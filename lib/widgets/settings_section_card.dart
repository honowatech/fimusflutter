import 'package:flutter/material.dart';

import '../utils/app_theme.dart';

/// Carte de section (Profil / Paramètres).
class SettingsSectionCard extends StatelessWidget {
  final String? title;
  final IconData? icon;
  final ThemeData theme;
  final List<Widget> children;
  final Widget? action;

  const SettingsSectionCard({
    super.key,
    this.title,
    this.icon,
    required this.theme,
    required this.children,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    // Carte à filet, sans ombre : le style vient du thème (`cardTheme`).
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title != null && icon != null) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.md,
              ),
              child: Row(
                children: [
                  Icon(icon, size: 20, color: theme.colorScheme.primary),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      title!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (action != null) action!,
                ],
              ),
            ),
            const Divider(height: 1),
          ],
          ...children,
        ],
      ),
    );
  }
}
