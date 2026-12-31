import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:monitrack/l10n/app_localizations.dart';
import '../../../providers/auth_provider.dart';
import '../../../services/auth_service.dart';
import '../../../utils/app_theme.dart';
import '../../../widgets/app_list_row.dart';
import '../../login_screen.dart';
import '../../../widgets/app_icons.dart';

/// Multicompte : liste des comptes connectés sur cet appareil, avec
/// changement de compte rapide et ajout d'un compte (dans la limite
/// configurée dans le backoffice).
void showAccountsSheet(BuildContext context) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) {
      return SafeArea(
        child: Consumer<AuthProvider>(
          builder: (context, authProvider, _) {
            final l10n = AppLocalizations.of(context)!;
            final theme = Theme.of(context);
            final activeUserId = authProvider.user != null
                ? AuthService.userIdOf(authProvider.user!)
                : null;

            return Padding(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(
                      left: AppSpacing.lg,
                      right: AppSpacing.sm,
                      bottom: AppSpacing.sm,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            l10n.accounts,
                            style: theme.textTheme.titleMedium,
                          ),
                        ),
                        IconButton(
                          tooltip: l10n.close,
                          icon: const Icon(AppIcons.close),
                          onPressed: () => Navigator.pop(sheetContext),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  ...authProvider.sessions.map((session) {
                    final sessionUserId = AuthService.userIdOf(session);
                    final isActive = sessionUserId == activeUserId;
                    final name =
                        session['name']?.toString() ?? l10n.user;
                    final subtitle = session['email']?.toString() ??
                        session['pseudo']?.toString() ??
                        '';
                    return AppListRow(
                      // Pastille au gabarit d'`AppListRow` : coche pour le
                      // compte actif, initiale pour les autres.
                      leading: Container(
                        width: 40,
                        height: 40,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color:
                              theme.colorScheme.primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(AppRadius.md),
                        ),
                        child: isActive
                            ? Icon(AppIcons.successFilled,
                                size: 20, color: theme.colorScheme.primary)
                            : Text(
                                name.isNotEmpty
                                    ? name.characters.first.toUpperCase()
                                    : '?',
                                style: theme.textTheme.titleSmall?.copyWith(
                                  color: theme.colorScheme.primary,
                                ),
                              ),
                      ),
                      title: name,
                      subtitle: subtitle.isEmpty ? null : subtitle,
                      showChevron: false,
                      trailing: isActive
                          ? Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.sm,
                                vertical: AppSpacing.xs,
                              ),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.primaryContainer,
                                borderRadius:
                                    BorderRadius.circular(AppRadius.sm),
                              ),
                              child: Text(
                                l10n.activeAccount,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: theme.colorScheme.onPrimaryContainer,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            )
                          : null,
                      onTap: isActive || sessionUserId == null
                          ? null
                          : () async {
                              Navigator.pop(sheetContext);
                              await authProvider.switchAccount(
                                  context, sessionUserId);
                            },
                    );
                  }),
                  const Divider(height: 1),
                  // Limite atteinte : la ligne reste visible, atténuée et
                  // inerte, avec l'explication en sous-titre.
                  Opacity(
                    opacity: authProvider.canAddAccount ? 1 : 0.5,
                    child: AppListRow(
                      icon: AppIcons.contact,
                      iconColor: authProvider.canAddAccount
                          ? null
                          : theme.colorScheme.onSurfaceVariant,
                      title: l10n.addAccount,
                      subtitle: !authProvider.canAddAccount
                          ? l10n.deviceAccountLimit(
                              authProvider.maxAccountsPerDevice)
                          : null,
                      onTap: authProvider.canAddAccount
                          ? () {
                              Navigator.pop(sheetContext);
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const LoginScreen(
                                      addAccountMode: true),
                                ),
                              );
                            }
                          : null,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      );
    },
  );
}
