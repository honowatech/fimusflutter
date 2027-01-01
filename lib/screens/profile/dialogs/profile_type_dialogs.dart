import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:monitrack/l10n/app_localizations.dart';
import '../../../config/platform_capabilities.dart';
import '../../../models/account_type.dart';
import '../../../providers/profile_provider.dart';
import '../../../utils/account_type_ui.dart';
import '../../../utils/app_theme.dart';
import '../../../widgets/app_feedback.dart';
import '../../../widgets/app_list_row.dart';
import '../../../widgets/app_icons.dart';

/// Feuille de sélection du nouveau profil d'utilisation (changement unique
/// et définitif).
void showProfileSelectionDialog(BuildContext context, String currentKey) {
  final l10n = AppLocalizations.of(context)!;
  final theme = Theme.of(context);
  final allTypes = [
    AccountType.particulier,
    AccountType.petitCommerce,
    AccountType.entreprise,
    AccountType.kiosque,
  ].where((t) => t.key != currentKey).toList();

  showModalBottomSheet(
    context: context,
    // Forme de la feuille : celle du thème (`bottomSheetTheme`).
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          vertical: AppSpacing.xl,
          horizontal: AppSpacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.profileTypeChooseNew,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              l10n.profileTypeChangeWarningOnce,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.warning,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            ...allTypes.map((type) {
              return AppListRow(
                icon: type.icon,
                title: type.localizedLabel(l10n),
                // La feuille a déjà ses marges horizontales.
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                onTap: () {
                  Navigator.pop(ctx);
                  showProfileChangeConfirmation(context, targetType: type.key);
                },
              );
            }),
          ],
        ),
      ),
    ),
  );
}

/// Confirmation du changement de profil d'utilisation (bouton neutralisé
/// pendant l'appel réseau / la migration locale).
void showProfileChangeConfirmation(
  BuildContext context, {
  required String targetType,
}) {
  final l10n = AppLocalizations.of(context)!;
  final theme = Theme.of(context);
  final profileProvider = Provider.of<ProfileProvider>(context, listen: false);
  final targetAccountType = AccountType.fromString(targetType);

  final String targetLabel = targetAccountType.localizedLabel(l10n);
  final String description;
  final IconData targetIcon;

  switch (targetAccountType) {
    case AccountType.particulier:
      description = l10n.profileChangeToPersonalDesc;
      targetIcon = AppIcons.profileSelected;
      break;
    case AccountType.petitCommerce:
      description = l10n.profileChangeToSmallBusinessDesc;
      targetIcon = AppIcons.productsSelected;
      break;
    case AccountType.entreprise:
      description = l10n.profileChangeToCompanyDesc;
      targetIcon = AppIcons.business;
      break;
    case AccountType.kiosque:
      description = PlatformCapabilities.of(context).canDialUssd
          ? l10n.profileChangeToKioskDesc
          : l10n.profileChangeToKioskDescNoUssd;
      targetIcon = AppIcons.pointOfSaleSelected;
      break;
  }

  showDialog(
    context: context,
    barrierDismissible: false,
    builder: (ctx) {
      bool isLoading = false;
      return StatefulBuilder(
        builder: (ctx, setModalState) {
          // Forme et style du titre : ceux du thème (`dialogTheme`).
          return AlertDialog(
            title: Row(
              children: [
                Icon(
                  AppIcons.swap,
                  color: theme.colorScheme.primary,
                  size: 24,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(child: Text(l10n.profileChangeTitle)),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Target profile badge
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.sm,
                    ),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          targetIcon,
                          size: 20,
                          color: theme.colorScheme.onPrimaryContainer,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Flexible(
                          child: Text(
                            targetLabel,
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: theme.colorScheme.onPrimaryContainer,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),

                  // Description
                  Text(
                    description,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),

                  // Warning box
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.warningContainer,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: Border.all(
                        color: theme.colorScheme.warningOutline,
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          AppIcons.warning,
                          color: theme.colorScheme.onWarningContainer,
                          size: 20,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            l10n.profileChangeWarning,
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: theme.colorScheme.onWarningContainer,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: isLoading ? null : () => Navigator.pop(ctx),
                child: Text(l10n.cancel),
              ),
              ElevatedButton(
                onPressed: isLoading
                    ? null
                    : () async {
                        setModalState(() => isLoading = true);
                        final success =
                            await profileProvider.changeProfileType(targetType);
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (context.mounted) {
                          showAppToast(
                            context,
                            success
                                ? l10n.profileChangeSuccess
                                : l10n.profileChangeError,
                            kind: success
                                ? AppToastKind.success
                                : AppToastKind.error,
                          );
                        }
                      },
                // Roue à la couleur du thème : pendant l'envoi le bouton est
                // neutralisé, une roue blanche y serait invisible en clair.
                child: isLoading
                    ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(l10n.confirmProfileChange),
              ),
            ],
          );
        },
      );
    },
  );
}
