import 'package:flutter/material.dart';
import 'package:monitrack/l10n/app_localizations.dart';
import 'package:provider/provider.dart';

import '../config/platform_capabilities.dart';
import '../models/account.dart';
import '../models/notification_preferences.dart';
import '../providers/account_provider.dart';
import '../providers/alert_settings_provider.dart';
import '../providers/expense_provider.dart';
import '../providers/notification_preferences_provider.dart';
import '../services/alerts/alert_settings.dart';
import '../services/alerts/alert_settings_store.dart';
import '../services/alerts/local_alerts_hook.dart';
import '../services/notification_permission_service.dart';
import '../utils/app_theme.dart';
import '../utils/category_normalizer.dart';
import '../widgets/amount_text.dart';
import '../widgets/app_feedback.dart';
import '../widgets/app_list_row.dart';
import '../widgets/app_pickers.dart';
import '../widgets/empty_state.dart';
import '../widgets/notification_preferences_card.dart';
import '../widgets/settings_section_card.dart';
import '../utils/formatters.dart';
import '../widgets/app_icons.dart';

/// Écran « Profil → Notifications ».
///
/// Regroupe l'état de la permission système, les interrupteurs par catégorie,
/// l'heure des rappels d'échéance et les heures calmes.
class NotificationSettingsScreen extends StatefulWidget {
  const NotificationSettingsScreen({super.key});

  @override
  State<NotificationSettingsScreen> createState() =>
      _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState extends State<NotificationSettingsScreen>
    with WidgetsBindingObserver {
  /// `null` tant que l'état des alarmes exactes n'a pas été lu.
  bool? _exactAlarmsAllowed;

  /// Devise du profil, utilisée pour afficher budgets et seuils.
  String _currency = AlertSettingsStore.fallbackCurrency;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshAll();
      final prefsProvider = context.read<NotificationPreferencesProvider>();
      // Cache local d'abord (lisible hors ligne), puis rafraîchissement
      // serveur.
      prefsProvider.loadCachedPreferences().then((_) {
        if (mounted) prefsProvider.fetchPreferences();
      });
      // Budgets et seuils : lecture locale, puis migration one-shot vers le
      // journal de synchronisation et push si nécessaire (cf.
      // AlertSettingsProvider.load).
      // `reload` et non `load` : un `sync/pull` a pu hydrater les budgets et
      // les seuils depuis un autre appareil pendant que l'écran était fermé.
      context.read<AlertSettingsProvider>().reload();
      _loadCurrency();
    });
  }

  Future<void> _loadCurrency() async {
    final currency = await const AlertSettingsStore().readCurrency();
    if (!mounted || currency == _currency) return;
    setState(() => _currency = currency);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    // Retour depuis les réglages système : l'autorisation a pu changer.
    if (state == AppLifecycleState.resumed) _refreshAll();
  }

  Future<void> _refreshAll() async {
    if (!mounted) return;
    final permissionService = context.read<NotificationPermissionService>();
    await permissionService.checkPermission();
    final allowed = await permissionService.canScheduleExactAlarms();
    if (!mounted) return;
    setState(() => _exactAlarmsAllowed = allowed);
  }

  // --- Permission système --------------------------------------------------

  /// Demande contextualisée : on explique d'abord pourquoi, puis on affiche la
  /// boîte de dialogue système (ou on renvoie vers les réglages si le système
  /// ne la présente plus).
  Future<void> _handlePermissionRequest(
    NotificationPermissionService service,
  ) async {
    final l10n = AppLocalizations.of(context)!;

    if (service.isPermanentlyDenied) {
      await service.openSettings();
      return;
    }

    final accepted = await showAppConfirm(
      context,
      title: l10n.notificationPermissionRationaleTitle,
      message: l10n.notificationPermissionRationaleBody,
      confirmLabel: l10n.notificationPermissionRationaleConfirm,
      cancelLabel: l10n.notificationPermissionRationaleDismiss,
    );

    if (!accepted || !mounted) return;

    final granted = await service.requestPermission();
    if (!mounted || granted) return;

    // Le système n'a pas (re)présenté la boîte de dialogue : seul un passage
    // par les réglages débloque la situation.
    if (service.isPermanentlyDenied) {
      showAppToast(
        context,
        l10n.notificationPermissionSettingsHint,
        actionLabel: l10n.notificationPermissionOpenSettings,
        onAction: service.openSettings,
      );
    }
  }

  /// Remplace la carte de permission sur les plateformes sans notification
  /// (web) : une information, aucun bouton.
  Widget _buildWebUnavailableCard(ThemeData theme, AppLocalizations l10n) {
    return SettingsSectionCard(
      title: l10n.notificationPermissionSection,
      children: [
        SettingsRow(
          icon: AppIcons.device,
          iconColor: theme.colorScheme.onSurfaceVariant,
          title: l10n.webNotificationsUnavailableTitle,
          description: l10n.webNotificationsUnavailableDesc,
        ),
      ],
    );
  }

  Widget _buildPermissionCard(ThemeData theme, AppLocalizations l10n) {
    return Consumer<NotificationPermissionService>(
      builder: (context, service, _) {
        final (IconData icon, Color color, String title, String description) =
            switch (service.status) {
          NotificationPermissionStatus.granted => (
              AppIcons.notificationsActive,
              theme.colorScheme.success,
              l10n.notificationPermissionGranted,
              l10n.notificationPermissionGrantedDesc,
            ),
          NotificationPermissionStatus.denied => (
              AppIcons.notificationsOff,
              theme.colorScheme.warning,
              l10n.notificationPermissionDenied,
              l10n.notificationPermissionDeniedDesc,
            ),
          NotificationPermissionStatus.unknown => (
              AppIcons.help,
              theme.colorScheme.onSurfaceVariant,
              l10n.notificationPermissionUnknown,
              l10n.notificationPermissionUnknownDesc,
            ),
        };

        return SettingsSectionCard(
          title: l10n.notificationPermissionSection,
          children: [
            SettingsRow(
              icon: icon,
              iconColor: color,
              title: title,
              description: description,
            ),
            if (!service.isExplicitlyGranted) ...[
              if (service.isPermanentlyDenied)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    0,
                    AppSpacing.lg,
                    AppSpacing.sm,
                  ),
                  child: Text(
                    l10n.notificationPermissionSettingsHint,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  0,
                  AppSpacing.lg,
                  AppSpacing.md,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: _refreshAll,
                      child: Text(l10n.notificationPermissionCheck),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    FilledButton.icon(
                      onPressed: () => _handlePermissionRequest(service),
                      icon: Icon(
                        service.isPermanentlyDenied
                            ? AppIcons.settings
                            : AppIcons.notificationsSelected,
                        size: 18,
                      ),
                      label: Text(
                        service.isPermanentlyDenied
                            ? l10n.notificationPermissionOpenSettings
                            : l10n.activate,
                      ),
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

  // --- Rappels -------------------------------------------------------------

  Future<void> _pickTime({
    required NotificationPreferencesProvider provider,
    required TimeOfDay initial,
    required NotificationPreferences Function(String) update,
  }) async {
    final l10n = AppLocalizations.of(context)!;
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked == null || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    final success = await provider.updatePreferences(
      update(NotificationPreferences.formatTime(picked)),
    );
    if (success || !mounted) return;
    messenger.showAppToast(l10n.notificationPreferencesSaveError);
  }

  /// Envoie des préférences modifiées et signale l'échec. Renvoie `true` si le
  /// serveur a enregistré la modification.
  Future<bool> _savePreferences(
    NotificationPreferencesProvider provider,
    NotificationPreferences next,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    final success = await provider.updatePreferences(next);
    if (success || !mounted) return success;
    messenger.showAppToast(l10n.notificationPreferencesSaveError);
    return false;
  }

  Future<void> _setQuietHoursEnabled(
    NotificationPreferencesProvider provider,
    NotificationPreferences prefs,
    bool enabled,
  ) =>
      _savePreferences(provider, prefs.copyWith(quietHoursEnabled: enabled));

  Widget _buildReminderCard(ThemeData theme, AppLocalizations l10n) {
    return Consumer<NotificationPreferencesProvider>(
      builder: (context, provider, _) {
        final prefs = provider.effectivePreferences;
        final busy = provider.isLoading || provider.isSaving;
        final crossesMidnight = prefs.quietHoursEnabled &&
            (prefs.quietStartTime.hour * 60 + prefs.quietStartTime.minute) >
                (prefs.quietEndTime.hour * 60 + prefs.quietEndTime.minute);

        return SettingsSectionCard(
          title: l10n.reminderScheduleSection,
          children: [
            SettingsRow(
              icon: AppIcons.alarm,
              title: l10n.reminderHourTitle,
              description: l10n.reminderHourDesc,
              trailing: Text(
                prefs.reminderTime.format(context),
                style: theme.textTheme.amount?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
              onTap: busy
                  ? null
                  : () => _pickTime(
                        provider: provider,
                        initial: prefs.reminderTime,
                        update: (value) => prefs.copyWith(reminderHour: value),
                      ),
            ),
            const Divider(height: 1),
            SettingsRow.toggle(
              icon: AppIcons.quietHours,
              iconColor: prefs.quietHoursEnabled
                  ? theme.colorScheme.primary
                  : theme.colorScheme.onSurfaceVariant,
              title: l10n.quietHoursTitle,
              description: l10n.quietHoursDesc,
              value: prefs.quietHoursEnabled,
              onChanged: busy
                  ? null
                  : (value) => _setQuietHoursEnabled(provider, prefs, value),
            ),
            if (prefs.quietHoursEnabled) ...[
              const Divider(height: 1),
              SettingsRow(
                indent: true,
                title: l10n.quietHoursStartLabel,
                trailing: Text(
                  prefs.quietStartTime.format(context),
                  style: theme.textTheme.amount,
                ),
                onTap: busy
                    ? null
                    : () => _pickTime(
                          provider: provider,
                          initial: prefs.quietStartTime,
                          update: (value) =>
                              prefs.copyWith(quietHoursStart: value),
                        ),
              ),
              SettingsRow(
                indent: true,
                title: l10n.quietHoursEndLabel,
                trailing: Text(
                  prefs.quietEndTime.format(context),
                  style: theme.textTheme.amount,
                ),
                onTap: busy
                    ? null
                    : () => _pickTime(
                          provider: provider,
                          initial: prefs.quietEndTime,
                          update: (value) =>
                              prefs.copyWith(quietHoursEnd: value),
                        ),
              ),
              if (crossesMidnight)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    SettingsRow.textIndent,
                    0,
                    AppSpacing.lg,
                    AppSpacing.md,
                  ),
                  child: Text(
                    l10n.quietHoursOvernightHint,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
            ],
          ],
        );
      },
    );
  }

  // --- Alertes locales (budget, solde bas, synchronisation) ----------------

  /// Marges d'une ligne posée dans un dialogue, qui a déjà les siennes.
  static const EdgeInsets _dialogRowPadding =
      EdgeInsets.symmetric(vertical: AppSpacing.sm);

  /// Montant affiché avec la devise du profil. Mêmes règles que
  /// `NotificationTexts.formatAmount` : pas de décimales pour un montant
  /// entier, deux sinon.
  Widget _amount(double value) => AmountText(
        value,
        currency: _currency,
        decimalPlaces:
            (value - value.roundToDouble()).abs() < 0.005 ? null : 2,
      );

  /// Réévalue les alertes après un changement de réglage : l'utilisateur voit
  /// immédiatement l'effet de son budget ou de son seuil.
  Future<void> _reevaluateAlerts() async {
    if (!mounted) return;
    await runLocalAlerts(context, force: true);
  }

  /// Saisie d'un montant (budget ou seuil). Renvoie `null` si l'utilisateur
  /// annule ; la suppression d'une valeur passe par le bouton dédié de la
  /// liste, jamais par ce retour.
  Future<double?> _promptAmount({
    required String title,
    required String fieldLabel,
    required bool positiveOnly,
    double? initial,
  }) {
    return showDialog<double>(
      context: context,
      builder: (dialogContext) => _AmountPromptDialog(
        title: title,
        fieldLabel: fieldLabel,
        positiveOnly: positiveOnly,
        initial: initial,
        currency: _currency,
      ),
    );
  }

  Future<void> _openBudgetsDialog() async {
    final l10n = AppLocalizations.of(context)!;
    final categories = [...context.read<ExpenseProvider>().expenseCategories]
      ..sort((a, b) => categorySortKey(a).compareTo(categorySortKey(b)));

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.alertBudgetsDialogTitle),
        content: SizedBox(
          width: double.maxFinite,
          child: categories.isEmpty
              ? EmptyState(
                  icon: AppIcons.categories,
                  title: l10n.alertNoCategories,
                  compact: true,
                )
              : Consumer<AlertSettingsProvider>(
                  builder: (context, provider, _) => ListView.builder(
                    shrinkWrap: true,
                    itemCount: categories.length,
                    itemBuilder: (context, index) {
                      final category = normalizeCategory(categories[index]);
                      final budget = provider.settings.budgetFor(category);
                      return AppListRow(
                        padding: _dialogRowPadding,
                        showChevron: false,
                        title: category,
                        subtitle: budget == null ? l10n.alertValueNotSet : null,
                        footer: budget == null ? null : _amount(budget),
                        trailing: budget == null
                            ? null
                            : IconButton(
                                icon: const Icon(AppIcons.close),
                                tooltip: l10n.delete,
                                onPressed: () =>
                                    provider.setCategoryBudget(category, null),
                              ),
                        onTap: () async {
                          final amount = await _promptAmount(
                            title: category,
                            fieldLabel: l10n.alertBudgetFieldLabel,
                            positiveOnly: true,
                            initial: budget,
                          );
                          if (amount == null) return;
                          await provider.setCategoryBudget(category, amount);
                        },
                      );
                    },
                  ),
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(l10n.close),
          ),
        ],
      ),
    );
    await _reevaluateAlerts();
  }

  Future<void> _openThresholdsDialog() async {
    final l10n = AppLocalizations.of(context)!;
    final accounts = <Account>[...context.read<AccountProvider>().accounts];

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.alertThresholdsDialogTitle),
        content: SizedBox(
          width: double.maxFinite,
          child: accounts.isEmpty
              ? EmptyState(
                  icon: AppIcons.account,
                  title: l10n.alertNoAccounts,
                  compact: true,
                )
              : Consumer<AlertSettingsProvider>(
                  builder: (context, provider, _) => ListView.builder(
                    shrinkWrap: true,
                    itemCount: accounts.length,
                    itemBuilder: (context, index) {
                      final account = accounts[index];
                      final threshold =
                          provider.settings.thresholdFor(account.id);
                      return AppListRow(
                        padding: _dialogRowPadding,
                        showChevron: false,
                        title: account.name,
                        subtitle:
                            threshold == null ? l10n.alertValueNotSet : null,
                        footer: threshold == null ? null : _amount(threshold),
                        trailing: threshold == null
                            ? null
                            : IconButton(
                                icon: const Icon(AppIcons.close),
                                tooltip: l10n.delete,
                                onPressed: () => provider.setAccountThreshold(
                                    account.id, null),
                              ),
                        onTap: () async {
                          final amount = await _promptAmount(
                            title: account.name,
                            fieldLabel: l10n.alertThresholdFieldLabel,
                            positiveOnly: false,
                            initial: threshold,
                          );
                          if (amount == null) return;
                          await provider.setAccountThreshold(
                              account.id, amount);
                        },
                      );
                    },
                  ),
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(l10n.close),
          ),
        ],
      ),
    );
    await _reevaluateAlerts();
  }

  /// Libellé du délai d'ancienneté.
  ///
  /// En jours quand la valeur en est un multiple, sinon en heures : le serveur
  /// accepte n'importe quel entier de [1, 720], pas seulement les choix
  /// proposés par cet écran (une valeur réglée depuis un autre client ne doit
  /// pas s'afficher « 0 jours »).
  String _unsyncedDelayLabel(AppLocalizations l10n, int hours) {
    if (hours >= 24 && hours % 24 == 0) {
      return l10n.alertUnsyncedDelayValue(hours ~/ 24);
    }
    return l10n.alertUnsyncedDelayHours(hours);
  }

  /// Délai d'ancienneté « données non synchronisées ».
  ///
  /// C'est la 14e clé du contrat (`unsynced_threshold_hours`) : elle vit sur le
  /// serveur, pas dans `AlertSettings`, qui n'en garde qu'un miroir hors ligne.
  Future<void> _pickUnsyncedDelay(
    NotificationPreferencesProvider provider,
    NotificationPreferences prefs,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final selected = await showAppSelect<int>(
      context,
      title: l10n.alertUnsyncedDelayTitle,
      options: [
        for (final hours in AlertSettings.unsyncedThresholdChoices)
          AppSelectOption<int>(
            value: hours,
            label: _unsyncedDelayLabel(l10n, hours),
          ),
      ],
      selected: prefs.unsyncedThresholdHours,
    );
    if (selected == null || !mounted) return;
    await _savePreferences(
      provider,
      prefs.copyWith(unsyncedThresholdHours: selected),
    );
    await _reevaluateAlerts();
  }

  Future<void> _resetEmissionState(AlertSettingsProvider provider) async {
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    await provider.resetEmissionState();
    if (!mounted) return;
    messenger.showAppToast(l10n.alertResetStateDone);
  }

  /// Carte « Alertes personnalisées ».
  ///
  /// Deux sources, volontairement séparées :
  ///  * les **interrupteurs de famille** et le **délai** viennent du serveur
  ///    (`NotificationPreferencesProvider`, 4 des 14 clés) — ils suivent
  ///    l'utilisateur d'un appareil à l'autre ;
  ///  * les **montants** (budgets, seuils) viennent d'`AlertSettingsProvider`,
  ///    et sont portables via la section `alert_settings` de la
  ///    synchronisation.
  Widget _buildLocalAlertsCard(ThemeData theme, AppLocalizations l10n) {
    return Consumer2<AlertSettingsProvider, NotificationPreferencesProvider>(
      builder: (context, provider, prefsProvider, _) {
        final settings = provider.settings;
        final prefs = prefsProvider.effectivePreferences;
        final busy = provider.isBusy ||
            prefsProvider.isLoading ||
            prefsProvider.isSaving;

        Widget subEntry({
          required IconData icon,
          required String title,
          required String subtitle,
          required bool enabled,
          required VoidCallback onTap,
        }) {
          // Atténuée quand la famille d'alertes est coupée ; simplement
          // inerte pendant un enregistrement.
          return SettingsRow(
            indent: true,
            title: title,
            description: subtitle,
            trailing: Icon(
              icon,
              size: 20,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            enabled: enabled,
            onTap: enabled && !busy ? onTap : null,
          );
        }

        return SettingsSectionCard(
          title: l10n.localAlertsSection,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.lg,
                AppSpacing.xs,
              ),
              child: Text(
                // `alertsLocalOnlyNotice` annonçait l'inverse (« enregistrés
                // sur cet appareil uniquement ») : depuis le sprint 7 ces
                // réglages suivent le compte. La clé a été supprimée.
                l10n.alertsPortableNotice,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            SettingsRow.toggle(
              icon: AppIcons.pieChart,
              iconColor: prefs.notifyBudgetThreshold
                  ? theme.colorScheme.primary
                  : theme.colorScheme.onSurfaceVariant,
              title: l10n.alertBudgetSwitchTitle,
              description: l10n.alertBudgetSwitchDesc,
              value: prefs.notifyBudgetThreshold,
              onChanged: busy
                  ? null
                  : (value) async {
                      await _savePreferences(prefsProvider,
                          prefs.copyWith(notifyBudgetThreshold: value));
                      await _reevaluateAlerts();
                    },
            ),
            subEntry(
              icon: AppIcons.chevron,
              title: l10n.alertBudgetsManageTitle,
              subtitle: settings.categoryBudgets.isEmpty
                  ? l10n.alertTrackedNone
                  : l10n.alertBudgetsCount(settings.categoryBudgets.length),
              enabled: prefs.notifyBudgetThreshold,
              onTap: _openBudgetsDialog,
            ),
            const Divider(height: 1),
            SettingsRow.toggle(
              icon: AppIcons.expensesSelected,
              iconColor: prefs.notifyLowBalance
                  ? theme.colorScheme.primary
                  : theme.colorScheme.onSurfaceVariant,
              title: l10n.alertLowBalanceSwitchTitle,
              description: l10n.alertLowBalanceSwitchDesc,
              value: prefs.notifyLowBalance,
              onChanged: busy
                  ? null
                  : (value) async {
                      await _savePreferences(prefsProvider,
                          prefs.copyWith(notifyLowBalance: value));
                      await _reevaluateAlerts();
                    },
            ),
            subEntry(
              icon: AppIcons.chevron,
              title: l10n.alertThresholdsManageTitle,
              subtitle: settings.accountThresholds.isEmpty
                  ? l10n.alertTrackedNone
                  : l10n.alertThresholdsCount(settings.accountThresholds.length),
              enabled: prefs.notifyLowBalance,
              onTap: _openThresholdsDialog,
            ),
            const Divider(height: 1),
            SettingsRow.toggle(
              icon: AppIcons.cloudUpload,
              iconColor: prefs.notifyUnsyncedData
                  ? theme.colorScheme.primary
                  : theme.colorScheme.onSurfaceVariant,
              title: l10n.alertUnsyncedSwitchTitle,
              description: l10n.alertUnsyncedSwitchDesc,
              value: prefs.notifyUnsyncedData,
              onChanged: busy
                  ? null
                  : (value) async {
                      await _savePreferences(prefsProvider,
                          prefs.copyWith(notifyUnsyncedData: value));
                      await _reevaluateAlerts();
                    },
            ),
            subEntry(
              icon: AppIcons.schedule,
              title: l10n.alertUnsyncedDelayTitle,
              subtitle: _unsyncedDelayLabel(
                  l10n, prefs.unsyncedThresholdHours),
              enabled: prefs.notifyUnsyncedData,
              onTap: () => _pickUnsyncedDelay(prefsProvider, prefs),
            ),
            const Divider(height: 1),
            SettingsRow(
              icon: AppIcons.reset,
              iconColor: theme.colorScheme.onSurfaceVariant,
              title: l10n.alertResetStateTitle,
              description: l10n.alertResetStateDesc,
              showChevron: false,
              onTap: busy ? null : () => _resetEmissionState(provider),
            ),
          ],
        );
      },
    );
  }

  // --- Alarmes exactes -----------------------------------------------------

  Future<void> _requestExactAlarms(
    NotificationPermissionService service,
  ) async {
    await service.requestExactAlarmPermission();
    // Sur Android 13+ le système ouvre une page dédiée : l'état réel n'est
    // connu qu'au retour dans l'app (cf. didChangeAppLifecycleState).
    final allowed = await service.canScheduleExactAlarms();
    if (!mounted) return;
    setState(() => _exactAlarmsAllowed = allowed);
  }

  Widget? _buildExactAlarmsCard(ThemeData theme, AppLocalizations l10n) {
    final service = context.read<NotificationPermissionService>();
    if (!service.supportsExactAlarms) return null;
    // Tant que l'état est inconnu, ou si tout est déjà autorisé, on n'affiche
    // aucun point d'entrée superflu.
    if (_exactAlarmsAllowed != false) return null;

    return SettingsSectionCard(
      title: l10n.exactAlarmsTitle,
      children: [
        SettingsRow(
          icon: AppIcons.alarmOff,
          iconColor: theme.colorScheme.warning,
          title: l10n.exactAlarmsMissing,
          description: l10n.exactAlarmsDesc,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            0,
            AppSpacing.lg,
            AppSpacing.md,
          ),
          child: Align(
            alignment: Alignment.centerRight,
            child: FilledButton.icon(
              onPressed: () => _requestExactAlarms(service),
              icon: const Icon(AppIcons.alarmAdd, size: 18),
              label: Text(l10n.exactAlarmsAllow),
            ),
          ),
        ),
      ],
    );
  }

  // --- Erreur de chargement ------------------------------------------------

  Widget _buildLoadErrorBanner(ThemeData theme, AppLocalizations l10n) {
    return Consumer<NotificationPreferencesProvider>(
      builder: (context, provider, _) {
        if (provider.lastError != NotificationPreferencesError.fetch) {
          return const SizedBox.shrink();
        }
        return Container(
          margin: const EdgeInsets.only(bottom: AppSpacing.lg),
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: theme.colorScheme.errorContainer,
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          child: Row(
            children: [
              Icon(
                AppIcons.offline,
                color: theme.colorScheme.onErrorContainer,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.notificationPreferencesLoadError,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onErrorContainer,
                      ),
                    ),
                    if (provider.preferences != null)
                      Text(
                        l10n.notificationPreferencesOfflineHint,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onErrorContainer,
                        ),
                      ),
                  ],
                ),
              ),
              TextButton(
                onPressed: provider.isLoading ? null : provider.fetchPreferences,
                child: Text(l10n.retry),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final exactAlarmsCard = _buildExactAlarmsCard(theme, l10n);
    // Web : ni permission système à demander, ni alertes locales (budget,
    // solde bas) à déclencher ici. Les préférences serveur, elles, restent
    // modifiables et s'appliquent au téléphone.
    final capabilities = PlatformCapabilities.of(context);
    final supportsLocal = capabilities.canScheduleLocalReminders;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.notificationSettingsTitle)),
      body: RefreshIndicator(
        onRefresh: () async {
          final provider = context.read<NotificationPreferencesProvider>();
          await _refreshAll();
          if (!mounted) return;
          await provider.fetchPreferences();
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            _buildLoadErrorBanner(theme, l10n),
            if (capabilities.supportsNotifications)
              _buildPermissionCard(theme, l10n)
            else
              _buildWebUnavailableCard(theme, l10n),
            const SizedBox(height: AppSpacing.lg),
            const NotificationPreferencesCard(),
            const SizedBox(height: AppSpacing.lg),
            _buildReminderCard(theme, l10n),
            if (supportsLocal) ...[
              const SizedBox(height: AppSpacing.lg),
              _buildLocalAlertsCard(theme, l10n),
            ],
            if (exactAlarmsCard != null) ...[
              const SizedBox(height: AppSpacing.lg),
              exactAlarmsCard,
            ],
            const SizedBox(height: AppSpacing.xl),
          ],
        ),
      ),
    );
  }
}

/// Boîte de saisie d'un montant (budget mensuel ou seuil de solde).
///
/// Renvoie le montant validé, ou `null` si l'utilisateur annule. La
/// suppression d'une valeur existante se fait depuis la liste, pas ici.
class _AmountPromptDialog extends StatefulWidget {
  const _AmountPromptDialog({
    required this.title,
    required this.fieldLabel,
    required this.positiveOnly,
    required this.currency,
    this.initial,
  });

  final String title;
  final String fieldLabel;

  /// `true` pour un budget (strictement positif), `false` pour un seuil de
  /// solde (zéro et valeurs négatives acceptés).
  final bool positiveOnly;

  final String currency;
  final double? initial;

  @override
  State<_AmountPromptDialog> createState() => _AmountPromptDialogState();
}

class _AmountPromptDialogState extends State<_AmountPromptDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initial == null ? '' : _plain(widget.initial!),
  );
  String? _error;

  /// Saisie initiale sans décimale inutile (« 10000 » plutôt que « 10000.0 »).
  static String _plain(double value) =>
      value == value.roundToDouble() ? value.toInt().toString() : '$value';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Accepte la virgule décimale (clavier francophone) et les espaces.
  double? _parse(String raw) {
    final cleaned =
        raw.trim().replaceAll(' ', '').replaceAll('\u00a0', '').replaceAll(',', '.');
    if (cleaned.isEmpty) return null;
    final value = double.tryParse(cleaned);
    if (value == null || !value.isFinite) return null;
    if (widget.positiveOnly && value <= 0) return null;
    return value;
  }

  void _submit() {
    final l10n = AppLocalizations.of(context)!;
    final value = _parse(_controller.text);
    if (value == null) {
      setState(() => _error = l10n.alertInvalidAmount);
      return;
    }
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _controller,
        autofocus: true,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(
          labelText: widget.fieldLabel,
          suffixText: MoneyFormatter.display(widget.currency),
          errorText: _error,
        ),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(onPressed: _submit, child: Text(l10n.save)),
      ],
    );
  }
}
