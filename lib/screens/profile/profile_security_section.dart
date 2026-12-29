import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:monitrack/l10n/app_localizations.dart';
import '../../providers/security_provider.dart';
import '../../widgets/app_list_row.dart';
import '../../widgets/settings_section_card.dart';
import 'dialogs/security_pin_dialogs.dart';
import '../../widgets/app_icons.dart';

/// Carte « Sécurité d'accès » : verrou par code PIN, changement de PIN et
/// déverrouillage biométrique.
class ProfileSecuritySection extends StatelessWidget {
  const ProfileSecuritySection({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;

    return Consumer<SecurityProvider>(
      builder: (context, securityProvider, _) {
        return SettingsSectionCard(
          title: l10n.accessSecurity,
          children: [
            SettingsRow(
              icon: AppIcons.lock,
              iconColor: securityProvider.isAppLockEnabled
                  ? scheme.primary
                  : scheme.onSurfaceVariant,
              title: l10n.lockApp,
              description: l10n.lockAppDesc,
              trailing: Switch(
                value: securityProvider.isAppLockEnabled,
                onChanged: (value) {
                  if (value) {
                    showSetPinDialog(context);
                  } else {
                    showDisablePinDialog(context);
                  }
                },
              ),
            ),
            if (securityProvider.isAppLockEnabled) ...[
              const Divider(height: 1),
              AppListRow(
                icon: AppIcons.pin,
                title: l10n.changePinCode,
                subtitle: l10n.changePinCodeDesc,
                onTap: () => showChangePinDialog(context),
              ),
              if (securityProvider.isBiometricsAvailable) ...[
                const Divider(height: 1),
                SettingsRow(
                  icon: AppIcons.fingerprint,
                  iconColor: securityProvider.isBiometricEnabled
                      ? scheme.primary
                      : scheme.onSurfaceVariant,
                  title: l10n.fingerprintFaceId,
                  description: l10n.unlockWithBiometrics,
                  trailing: Switch(
                    value: securityProvider.isBiometricEnabled,
                    onChanged: (value) async {
                      await securityProvider.setBiometricEnabled(
                        value,
                      );
                    },
                  ),
                ),
              ],
            ],
          ],
        );
      },
    );
  }
}
