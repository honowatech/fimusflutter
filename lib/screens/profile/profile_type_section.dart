import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:monitrack/l10n/app_localizations.dart';
import '../../providers/profile_provider.dart';
import '../../utils/account_type_ui.dart';
import '../../widgets/app_list_row.dart';
import '../../widgets/settings_section_card.dart';
import 'dialogs/profile_type_dialogs.dart';
import '../../widgets/app_icons.dart';

/// Carte « Profil d'utilisation » : type de compte courant et bascule
/// unique vers un autre type.
class ProfileTypeSection extends StatelessWidget {
  const ProfileTypeSection({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;

    return Consumer<ProfileProvider>(
      builder: (context, profileProv, _) {
        final currentProfile = profileProv.profile;
        final accountType = currentProfile.accountType;
        final isLocked = currentProfile.hasChangedType;

        return SettingsSectionCard(
          title: l10n.profileTypeSection,
          children: [
            // La valeur porte le titre, son libellé passe en sous-titre.
            AppListRow(
              icon: accountType.icon,
              title: accountType.localizedLabel(l10n),
              subtitle: l10n.currentProfileType,
            ),
            const Divider(height: 1),
            if (isLocked) ...[
              SettingsRow(
                icon: AppIcons.lock,
                iconColor: scheme.onSurfaceVariant,
                title: l10n.profileTypePermanent,
                description: l10n.profileTypeAlreadyChanged,
              ),
            ] else ...[
              AppListRow(
                icon: AppIcons.swap,
                title: l10n.changeProfileAction,
                subtitle: l10n.profileTypeOneTimeHint,
                onTap: () => showProfileSelectionDialog(
                  context,
                  accountType.key,
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}
