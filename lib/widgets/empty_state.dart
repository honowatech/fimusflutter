import 'package:flutter/material.dart';

import '../utils/app_theme.dart';
import 'app_icons.dart';

/// État vide d'une liste : pictogramme dans un médaillon, titre, explication
/// et action facultative.
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;

  /// Icône facultative du bouton d'action.
  final IconData? actionIcon;

  /// Version resserrée, pour un état vide logé dans une carte ou une section
  /// plutôt que sur toute la page.
  final bool compact;

  const EmptyState({
    super.key,
    this.icon = AppIcons.empty,
    required this.title,
    this.message,
    this.actionLabel,
    this.onAction,
    this.actionIcon,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    // Défilable : dans une zone de hauteur fixe (graphique, page courte), un
    // texte agrandi par la taille de police système défile au lieu de
    // déborder.
    return Center(
      child: SingleChildScrollView(
        child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Padding(
          padding: EdgeInsets.all(compact ? AppSpacing.lg : AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: compact ? 48 : 72,
                height: compact ? 48 : 72,
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: 0.10),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: compact ? 24 : 32, color: scheme.primary),
              ),
              SizedBox(height: compact ? AppSpacing.md : AppSpacing.lg),
              Text(
                title,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (message != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  message!,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
              if (actionLabel != null) ...[
                const SizedBox(height: AppSpacing.xl),
                if (actionIcon != null)
                  FilledButton.icon(
                    onPressed: onAction,
                    icon: Icon(actionIcon, size: 20),
                    label: Text(actionLabel!),
                  )
                else
                  FilledButton(onPressed: onAction, child: Text(actionLabel!)),
              ],
            ],
          ),
        ),
        ),
      ),
    );
  }
}
