import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:monitrack/l10n/app_localizations.dart';
import '../../providers/auth_provider.dart';
import '../../utils/app_theme.dart';
import '../../widgets/app_feedback.dart';
import '../../widgets/app_list_row.dart';
import '../../widgets/settings_section_card.dart';
import '../contacts_screen.dart';
import '../login_screen.dart';
import 'dialogs/account_actions_dialogs.dart';
import 'dialogs/accounts_sheet.dart';
import '../../widgets/app_icons.dart';

/// Carte « Compte & Synchronisation » de l'onglet « Mon compte » :
/// identité du compte connecté, pseudo, contacts, synchronisation,
/// comptes multiples, déconnexion et suppression de compte.
class ProfileAccountSection extends StatelessWidget {
  const ProfileAccountSection({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return Consumer<AuthProvider>(
      builder: (context, authProvider, _) {
        final email = authProvider.user?['email']?.toString() ?? '';
        return SettingsSectionCard(
          children: [
            if (authProvider.isAuthenticated) ...[
              AppListRow(
                icon: AppIcons.profileSelected,
                title: authProvider.user?['name'] ?? l10n.user,
                subtitle: email.isEmpty ? null : email,
                selectable: true,
              ),
              const Divider(height: 1),
              AppListRow(
                icon: AppIcons.key,
                title: l10n.myPseudo,
                subtitle: authProvider.userPseudo ?? l10n.notDefined,
                selectable: true,
                trailing: IconButton(
                  tooltip: l10n.copyUsername,
                  icon: const Icon(AppIcons.copy),
                  onPressed: () {
                    final pseudo = authProvider.userPseudo;
                    if (pseudo != null) {
                      Clipboard.setData(
                        ClipboardData(text: pseudo),
                      );
                      showAppToast(context, l10n.pseudoCopied);
                    }
                  },
                ),
              ),
              const Divider(height: 1),
              AppListRow(
                icon: AppIcons.peopleSelected,
                title: l10n.myContacts,
                subtitle: l10n.manageContactsDesc,
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const ContactsScreen(),
                    ),
                  );
                },
              ),
              const Divider(height: 1),
              AppListRow(
                // Pendant la synchronisation, la roue prend la place de la
                // pastille (même encombrement) et la ligne devient inerte.
                icon: authProvider.isSyncing ? null : AppIcons.sync,
                leading: authProvider.isSyncing
                    ? const SizedBox(
                        width: 40,
                        height: 40,
                        child: Center(
                          child: SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        ),
                      )
                    : null,
                title: l10n.syncNow,
                subtitle: l10n.syncNowDesc,
                onTap: authProvider.isSyncing
                    ? null
                    : () async {
                        final result = await authProvider.syncNow(
                          context,
                        );
                        if (context.mounted) {
                          showAppToast(
                            context,
                            result.success
                                ? l10n.syncComplete(
                                    result.pushed,
                                    result.pulled,
                                  )
                                : l10n.syncError(
                                    result.error ?? '',
                                  ),
                            kind: result.success
                                ? AppToastKind.success
                                : AppToastKind.error,
                          );
                        }
                      },
              ),
              const Divider(height: 1),
              // --- Multicompte : comptes connectés sur cet appareil ---
              AppListRow(
                icon: AppIcons.switchAccount,
                title: l10n.accounts,
                subtitle: authProvider.sessions.length > 1
                    ? l10n.accountsCount(authProvider.sessions.length)
                    : l10n.accountsDesc,
                onTap: () => showAccountsSheet(context),
              ),
              const Divider(height: 1),
              AppListRow(
                icon: AppIcons.logout,
                title: l10n.logout,
                destructive: true,
                showChevron: false,
                onTap: () => confirmAndLogout(context, authProvider),
              ),
              const Divider(height: 1),
              AppListRow(
                icon: AppIcons.deleteForever,
                title: l10n.deleteUserAccount,
                destructive: true,
                showChevron: false,
                onTap: () => confirmAndDeleteAccount(context, authProvider),
              ),
            ] else ...[
              Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      l10n.loginToSync,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    ElevatedButton.icon(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const LoginScreen(),
                          ),
                        );
                      },
                      icon: const Icon(AppIcons.login),
                      label: Text(l10n.login),
                    ),
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}
