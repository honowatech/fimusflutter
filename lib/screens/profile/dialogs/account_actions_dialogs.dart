import 'package:flutter/material.dart';
import 'package:monitrack/l10n/app_localizations.dart';
import '../../../providers/auth_provider.dart';
import '../../../widgets/app_feedback.dart';

/// Déconnexion : confirmation puis retour à l'écran de connexion.
/// Déplacé tel quel depuis le `onTap` de la carte « Compte ».
Future<void> confirmAndLogout(
  BuildContext context,
  AuthProvider authProvider,
) async {
  final l10n = AppLocalizations.of(context)!;
  final confirm = await showAppConfirm(
    context,
    title: l10n.logoutTitle,
    message: l10n.logoutConfirmBody,
    confirmLabel: l10n.logout,
    destructive: true,
  );
  if (confirm && context.mounted) {
    // `_AuthGate` (racine) affiche l'écran voulu : la connexion, ou l'accueil
    // d'un autre compte resté connecté sur l'appareil.
    final navigator = Navigator.of(context);
    await authProvider.logout(context: context);
    if (navigator.mounted) {
      navigator.popUntil((route) => route.isFirst);
    }
  }
}

/// Suppression définitive du compte utilisateur : confirmation, voile de
/// progression bloquant, puis retour à l'écran de connexion.
/// Déplacé tel quel depuis le `onTap` de la carte « Compte ».
Future<void> confirmAndDeleteAccount(
  BuildContext context,
  AuthProvider authProvider,
) async {
  final l10n = AppLocalizations.of(context)!;
  final confirm = await showAppConfirm(
    context,
    title: l10n.deleteUserAccountConfirm,
    message: l10n.deleteUserAccountWarning,
    confirmLabel: l10n.delete,
    destructive: true,
  );
  if (confirm && context.mounted) {
    // Pris avant l'attente : dès que le compte est supprimé, `_AuthGate`
    // démonte le profil et `context` n'est plus utilisable, alors que le
    // voile de progression doit toujours être fermé.
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => const Center(
          child: CircularProgressIndicator(),
        ),
      );
      await authProvider.deleteAccount(context: context);
      if (navigator.mounted) {
        navigator.popUntil((route) => route.isFirst);
        messenger.showAppToast(
          l10n.accountDeletedSuccess,
          kind: AppToastKind.success,
        );
      }
    } catch (e) {
      // Détail technique gardé dans les logs, message générique à l'écran.
      debugPrint('account_actions_dialogs : action de compte échouée : $e');
      if (context.mounted) {
        Navigator.pop(context);
        showAppToast(
          context,
          l10n.genericErrorRetry,
          kind: AppToastKind.error,
        );
      }
    }
  }
}
