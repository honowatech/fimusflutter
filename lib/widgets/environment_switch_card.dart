import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:monitrack/l10n/app_localizations.dart';
import '../config/app_environment.dart';
import '../providers/app_config_provider.dart';
import '../utils/app_theme.dart';
import 'settings_section_card.dart';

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
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.purgeTestDbTitle),
        content: Text(l10n.purgeTestDbBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              l10n.purge,
              style: TextStyle(color: Theme.of(ctx).colorScheme.error),
            ),
          ),
        ],
      ),
    );
    if (confirm == true) await appConfig.clearPreprodDatabase();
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
    final preprodAmber = scheme.tone(
      light: const Color(0xFFFF8F00), // Colors.amber.shade800
      dark: scheme.warning,
    );
    final okGreen = scheme.tone(
      light: const Color(0xFF4CAF50), // Colors.green
      dark: scheme.success,
    );
    final okGreenStrong = scheme.tone(
      light: const Color(0xFF388E3C), // Colors.green.shade700
      dark: scheme.success,
    );
    final koRed = scheme.tone(
      light: const Color(0xFFF44336), // Colors.red
      dark: scheme.error,
    );
    final koRedStrong = scheme.tone(
      light: const Color(0xFFD32F2F), // Colors.red.shade700
      dark: scheme.error,
    );
    final appConfig = context.watch<AppConfigProvider>();
    final env = appConfig.environment;
    final testResult = appConfig.lastConnectionTest;
    // Web servi par l'un des deux serveurs : l'environnement est celui de
    // l'origine, la carte n'offre plus que l'information et le test.
    final locked = appConfig.isLockedByOrigin;
    final envIcon = Icon(
      env.isPreprod ? Icons.science_rounded : Icons.cloud_done_rounded,
      color: env.isPreprod ? preprodAmber : okGreen,
    );
    final envTitle = Text(
      env.isPreprod ? l10n.devModeLocalDb : l10n.productionMode,
      style: const TextStyle(fontWeight: FontWeight.bold),
    );

    return SettingsSectionCard(
      title: l10n.environmentDevMode,
      icon: Icons.swap_horiz_rounded,
      theme: theme,
      children: [
        if (locked)
          ListTile(
            leading: envIcon,
            title: envTitle,
            subtitle: Text(l10n.environmentLockedByOrigin(env.host)),
          )
        else
          // Un seul clic : l'interrupteur bascule et redémarre l'application.
          SwitchListTile(
            secondary: envIcon,
            title: envTitle,
            subtitle: Text(
              env.isPreprod
                  ? l10n.connectedToLocalDb(AppEnvironment.preproduction.host)
                  : l10n.connectedToOnlineServer(
                      AppEnvironment.production.host),
            ),
            value: env.isPreprod,
            onChanged: (toPreprod) => appConfig.switchTo(toPreprod
                ? AppEnvironment.preproduction
                : AppEnvironment.production),
          ),
        const Divider(height: 1, indent: 16),
        Padding(
          padding: const EdgeInsets.all(16.0),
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
                        : const Icon(Icons.network_check_rounded, size: 18),
                    label: Text(l10n.testConnection),
                  ),
                  const SizedBox(width: 8),
                  if (testResult != null)
                    Expanded(
                      child: Text(
                        _describe(l10n, testResult),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: testResult.isSuccess
                              ? okGreenStrong
                              : koRedStrong,
                        ),
                      ),
                    ),
                ],
              ),
              if (env.isPreprod) ...[
                const SizedBox(height: 8),
                const Divider(),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => _purge(context, appConfig, l10n),
                      icon: Icon(Icons.delete_outline, size: 16, color: koRed),
                      label: Text(l10n.purgeTests,
                          style: TextStyle(color: koRed)),
                    ),
                    if (!locked)
                      TextButton.icon(
                        onPressed: () =>
                            appConfig.switchTo(AppEnvironment.production),
                        icon: Icon(Icons.cloud_done_outlined,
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
          const Divider(height: 1, indent: 16),
          ListTile(
            leading: const Icon(Icons.restart_alt_rounded),
            title: Text(l10n.resetToLaunchProfile),
            subtitle: Text(appConfig.launchDefault.host),
            onTap: appConfig.resetToLaunchDefault,
          ),
        ],
      ],
    );
  }
}
