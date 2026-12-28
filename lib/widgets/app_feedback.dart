import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../utils/app_theme.dart';
import 'app_icons.dart';

/// Ton d'un message bref affiché en bas d'écran.
enum AppToastKind { neutral, success, error, warning }

/// Point d'entrée unique des messages brefs (remplace les `SnackBar` écrits à
/// la main dans les écrans).
///
/// Affiche un bandeau flottant avec une icône selon [kind]. Les messages se
/// suivent en file, comme avant : un nouveau message ne ferme pas un bandeau
/// en cours (par exemple celui qui propose d'annuler une suppression).
/// Sans [ScaffoldMessenger] au-dessus de [context], ne fait rien.
void showAppToast(
  BuildContext context,
  String message, {
  AppToastKind kind = AppToastKind.neutral,
  Duration? duration,
  String? actionLabel,
  VoidCallback? onAction,
}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger.showAppToast(
    message,
    kind: kind,
    duration: duration,
    actionLabel: actionLabel,
    onAction: onAction,
  );
}

/// Variante pour les cas où le [ScaffoldMessengerState] a été capturé avant
/// un `await` (le `BuildContext` d'origine peut ne plus être monté).
extension AppToastMessenger on ScaffoldMessengerState {
  void showAppToast(
    String message, {
    AppToastKind kind = AppToastKind.neutral,
    Duration? duration,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    if (!mounted) return;
    final scheme = Theme.of(context).colorScheme;
    final (Color background, IconData? icon) = switch (kind) {
      AppToastKind.neutral => (scheme.inverseSurface, null),
      AppToastKind.success => (scheme.success, AppIcons.success),
      AppToastKind.error => (scheme.error, AppIcons.error),
      AppToastKind.warning => (scheme.warning, AppIcons.warning),
    };
    // Texte clair ou sombre selon le fond : les teintes sémantiques sont
    // foncées en thème clair et claires en thème sombre.
    final foreground = kind == AppToastKind.neutral
        ? scheme.onInverseSurface
        : (ThemeData.estimateBrightnessForColor(background) == Brightness.dark
            ? Colors.white
            : Colors.black87);

    showSnackBar(
      SnackBar(
        backgroundColor: background,
        duration: duration ?? const Duration(seconds: 4),
        content: Row(
          children: [
            if (icon != null) ...[
              Icon(icon, color: foreground, size: 20),
              const SizedBox(width: AppSpacing.md),
            ],
            Expanded(
              child: Text(message, style: TextStyle(color: foreground)),
            ),
          ],
        ),
        action: actionLabel == null
            ? null
            : SnackBarAction(
                label: actionLabel,
                textColor: foreground,
                onPressed: onAction ?? () {},
              ),
      ),
    );
  }
}

/// Point d'entrée unique des confirmations (remplace les `AlertDialog` à deux
/// boutons écrits à la main).
///
/// Renvoie `true` si l'utilisateur confirme, `false` s'il annule ou ferme le
/// dialogue. [destructive] colore le bouton de confirmation en rouge
/// (suppression, action irréversible). [cancelLabel] vaut « Annuler » par
/// défaut.
Future<bool> showAppConfirm(
  BuildContext context, {
  required String title,
  String? message,
  required String confirmLabel,
  String? cancelLabel,
  bool destructive = false,
  IconData? icon,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) {
      final theme = Theme.of(ctx);
      final scheme = theme.colorScheme;
      final l10n = AppLocalizations.of(ctx);
      return AlertDialog(
        icon: icon == null
            ? null
            : Icon(icon, color: destructive ? scheme.error : scheme.primary),
        title: Text(title),
        content: message == null ? null : Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(cancelLabel ?? l10n?.cancel ?? 'Cancel'),
          ),
          FilledButton(
            style: destructive
                ? FilledButton.styleFrom(
                    backgroundColor: scheme.error,
                    foregroundColor: scheme.onError,
                  )
                : null,
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(confirmLabel),
          ),
        ],
      );
    },
  );
  return result ?? false;
}
