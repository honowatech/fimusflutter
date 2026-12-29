import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:monitrack/l10n/app_localizations.dart';
import '../config/app_environment.dart';
import '../providers/app_config_provider.dart';
import '../utils/app_theme.dart';
import 'app_feedback.dart';
import 'settings_section_card.dart';
import 'app_icons.dart';

/// Carte « Environnement » du profil (administrateur / debug) : un
/// interrupteur bascule entre production (fimus.honowa.com) et
/// préproduction (prefimus.honowa.com), avec test de connexion et purge de
/// la base locale de préprod. Chaque bascule passe par
/// [AppConfigProvider.switchTo], qui redémarre l'application sur le nouvel
/// environnement (API, session et base isolées).
class EnvironmentSwitchCard extends StatelessWidget {
  const EnvironmentSwitchCard({super.key});

  Future<void> _purge(BuildContext context, AppConfigProvider appConfig,
      AppLocalizations l10n) async {
    final confirm = await showAppConfirm(
      context,
      title: l10n.purgeTestDbTitle,
      message: l10n.purgeTestDbBody,
      confirmLabel: l10n.purge,
      destructive: true,
    );
    if (confirm) await appConfig.clearPreprodDatabase();
  }

  String _describe(AppLocalizations l10n, ConnectionTestResult result) =>
      switch (result.status) {
        ConnectionTestStatus.success =>
          l10n.connectionTestOk(result.latencyMs ?? 0),
        ConnectionTestStatus.httpError =>
          l10n.connectionTestHttpStatus(result.statusCode ?? 0),
        ConnectionTestStatus.timeout => l10n.connectionTestTimeout,
        ConnectionTestStatus.refused => l10n.connectionTestRefused,
        ConnectionTestStatus.error =>
          l10n.connectionTestError(result.message ?? ''),
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    // Teintes d'état du thème, lisibles en clair comme en sombre.
    final preprodAmber = scheme.warning;
    final okGreen = scheme.success;
    final koRed = scheme.error;
    final appConfig = context.watch<AppConfigProvider>();
    final env = appConfig.environment;
    final testResult = appConfig.lastConnectionTest;
    // Web servi par l'un des deux serveurs : l'environnement est celui de
    // l'origine, la carte n'offre plus que l'information et le test.
    final locked = appConfig.isLockedByOrigin;
    final envIcon =
        env.isPreprod ? AppIcons.experimental : AppIcons.cloudDone;
    final envColor = env.isPreprod ? preprodAmber : okGreen;
    final envTitle =
        env.isPreprod ? l10n.devModeLocalDb : l10n.productionMode;

    return SettingsSectionCard(
      title: l10n.environmentDevMode,
      children: [
        if (locked)
          SettingsRow(
            icon: envIcon,
            iconColor: envColor,
            title: envTitle,
            description: l10n.environmentLockedByOrigin(env.host),
          )
        else
          // Un seul clic : l'interrupteur bascule et redémarre l'application.
          SettingsRow.toggle(
            icon: envIcon,
            iconColor: envColor,
            title: envTitle,
            description: env.isPreprod
                ? l10n.connectedToLocalDb(AppEnvironment.preproduction.host)
                : l10n.connectedToOnlineServer(AppEnvironment.production.host),
            value: env.isPreprod,
            onChanged: (toPreprod) => appConfig.switchTo(toPreprod
                ? AppEnvironment.preproduction
                : AppEnvironment.production),
          ),
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  ElevatedButton.icon(
                    onPressed: appConfig.isTestingConnection
                        ? null
                        : appConfig.testConnection,
                    icon: appConfig.isTestingConnection
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(AppIcons.network, size: 18),
                    label: Text(l10n.testConnection),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  if (testResult != null)
                    Expanded(
                      child: Text(
                        _describe(l10n, testResult),
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: testResult.isSuccess ? okGreen : koRed,
                        ),
                      ),
                    ),
                ],
              ),
              if (env.isPreprod) ...[
                const SizedBox(height: AppSpacing.sm),
                const Divider(),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: AppSpacing.sm,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => _purge(context, appConfig, l10n),
                      icon: Icon(AppIcons.delete, size: 16, color: koRed),
                      label: Text(l10n.purgeTests,
                          style: TextStyle(color: koRed)),
                    ),
                    if (!locked)
                      TextButton.icon(
                        onPressed: () =>
                            appConfig.switchTo(AppEnvironment.production),
                        icon: Icon(AppIcons.cloudDone,
                            size: 16, color: okGreen),
                        label: Text(l10n.backToProduction,
                            style: TextStyle(color: okGreen)),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
        if (!locked && env != appConfig.launchDefault) ...[
          const Divider(height: 1),
          SettingsRow(
            icon: AppIcons.reset,
            iconColor: scheme.onSurfaceVariant,
            title: l10n.resetToLaunchProfile,
            description: appConfig.launchDefault.host,
            showChevron: false,
            onTap: appConfig.resetToLaunchDefault,
          ),
        ],
      ],
    );
  }
}
