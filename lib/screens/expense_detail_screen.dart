import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:monitrack/l10n/app_localizations.dart';
import '../providers/account_provider.dart';
import '../providers/auth_provider.dart';
import '../providers/expense_provider.dart';
import '../providers/profile_provider.dart';
import '../models/account.dart';
import '../models/expense.dart';
import '../utils/formatters.dart';
import '../utils/translation_helper.dart';
import 'add_expense_screen.dart';
import 'add_scheduled_expense_screen.dart';
import '../utils/app_theme.dart';
import '../widgets/amount_text.dart';
import '../widgets/app_feedback.dart';
import '../widgets/app_icons.dart';
import '../widgets/app_selectable.dart';

/// Détail complet d'une opération (dépense, revenu, dette ou opération
/// programmée). Accessible par un clic sur une ligne de l'historique.
class ExpenseDetailScreen extends StatefulWidget {
  final Expense expense;

  const ExpenseDetailScreen({super.key, required this.expense});

  @override
  State<ExpenseDetailScreen> createState() => _ExpenseDetailScreenState();
}

class _ExpenseDetailScreenState extends State<ExpenseDetailScreen> {
  bool get _isIncome => _expense.type == 'income';

  /// Version à jour de l'opération (reflète une éventuelle modification).
  Expense get _expense {
    return Provider.of<ExpenseProvider>(context, listen: false)
        .expenses
        .firstWhere(
          (e) => e.id == widget.expense.id,
          orElse: () => widget.expense,
        );
  }

  String _formatDateTime(DateTime dt) {
    final local = dt.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    final time = '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
    return '$day/$month/${local.year} à $time';
  }

  String _recordedByLabel(AppLocalizations l10n) {
    final creatorName = _expense.creatorName;
    if (creatorName != null && creatorName.trim().isNotEmpty) {
      return creatorName.trim();
    }
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final currentUserId = authProvider.user?['id']?.toString() ?? authProvider.user?['uuid']?.toString();
    if (_expense.creatorId != null &&
        _expense.creatorId.toString() == currentUserId?.toString()) {
      return l10n.me;
    }
    return '—';
  }

  String _accountName(AppLocalizations l10n) {
    final accountId = _expense.accountId;
    if (accountId == null || accountId.isEmpty) return l10n.noAccount;
    final accountProvider = Provider.of<AccountProvider>(context, listen: false);
    final account = accountProvider.accounts.firstWhere(
      (a) => a.id == accountId,
      orElse: () => Account(id: accountId, name: l10n.unknownAccount, balance: 0.0),
    );
    return account.name.isNotEmpty ? account.name : l10n.untitled;
  }

  String _debtStatusLabel(String status, AppLocalizations l10n) {
    switch (status) {
      case 'pending':
        return l10n.debtStatusPending;
      case 'accepted':
        return l10n.debtStatusAccepted;
      default:
        return status;
    }
  }

  void _edit() {
    if (_expense.scheduleStatus == 'scheduled') {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => AddScheduledExpenseScreen(initialExpense: _expense),
        ),
      );
    } else {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => AddExpenseScreen(
            expenseToEdit: _expense,
            isIncome: _isIncome,
          ),
        ),
      );
    }
  }

  /// Libellé traduit d'une unité de durée stockée en base ('Mois'/'Années').
  String _durationUnitLabel(AppLocalizations l10n, String value) {
    switch (value) {
      case 'Années':
        return l10n.years;
      case 'Mois':
        return l10n.months;
      default:
        return value;
    }
  }

  /// Libellé traduit d'une fréquence de remboursement stockée en base.
  String _frequencyLabel(AppLocalizations l10n, String value) {
    switch (value) {
      case 'Mensuelle':
        return l10n.frequencyMonthly;
      case 'Hebdomadaire':
        return l10n.frequencyWeekly;
      case 'Quotidienne':
        return l10n.frequencyDaily;
      case 'Annuelle':
        return l10n.frequencyAnnual;
      default:
        return value;
    }
  }

  Future<void> _confirmDelete() async {
    final l10n = AppLocalizations.of(context)!;
    final expenseProvider = Provider.of<ExpenseProvider>(context, listen: false);
    final accountProvider = Provider.of<AccountProvider>(context, listen: false);

    final confirmed = await showAppConfirm(
      context,
      title: l10n.deleteEntryConfirm,
      message: l10n.deleteEntryWarning,
      confirmLabel: l10n.delete,
      cancelLabel: l10n.cancel,
      destructive: true,
    );
    if (!confirmed) return;

    // Une opération programmée n'a jamais été imputée : rien à rendre au solde.
    if (_expense.scheduleStatus == 'scheduled') {
      await expenseProvider.deleteExpense(_expense.id);
      if (mounted) Navigator.pop(context);
      return;
    }

    // Suppression et réajustement du solde (converti) dans une transaction
    // unique, portée par le provider.
    final result = await expenseProvider.deleteExpenseAndAdjustBalance(
      _expense,
      accountProvider: accountProvider,
    );
    if (!mounted) return;
    // Refus : la ligne est toujours là, on reste sur le détail.
    if (!result.isSuccess) {
      showAppToast(
        context,
        result.isRateUnavailable
            ? l10n.balanceRateUnavailable(
                result.missingFrom ?? '?', result.missingTo ?? '?')
            : l10n.operationNotFound,
        kind: AppToastKind.error,
      );
      return;
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    // Réagit aux modifications de l'opération (ex: retour depuis l'écran de
    // modification) pour rafraîchir le détail affiché.
    Provider.of<ExpenseProvider>(context);
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    final currency = Provider.of<ProfileProvider>(context).profile.currency;
    final isScheduled = _expense.scheduleStatus == 'scheduled';

    // Compte partagé : on met en avant la personne à l'origine de l'opération
    // quand elle n'est pas l'utilisateur courant.
    final Account? linkedAccount = _expense.accountId != null
        ? Provider.of<AccountProvider>(context, listen: false)
            .accounts
            .where((a) => a.id == _expense.accountId)
            .firstOrNull
        : null;
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final currentUserId = authProvider.user?['id']?.toString() ?? authProvider.user?['uuid']?.toString();
    final createdByOther = linkedAccount != null &&
        linkedAccount.isShared &&
        _expense.creatorId != null &&
        _expense.creatorId.toString() != currentUserId?.toString() &&
        (_expense.creatorName != null && _expense.creatorName!.trim().isNotEmpty);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.detailsTitle),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHeader(l10n, currency),
            const SizedBox(height: AppSpacing.lg),

            if (createdByOther) ...[
              _buildSharedAccountBanner(l10n),
              const SizedBox(height: AppSpacing.lg),
            ],

            _buildSectionCard([
              _DetailRow(
                icon: AppIcons.swapVertical,
                label: l10n.typeLabel,
                value: _isIncome ? l10n.income : l10n.expense,
                valueColor:
                    _isIncome ? colorScheme.income : colorScheme.expense,
              ),
              _DetailRow(
                icon: AppIcons.event,
                label: l10n.operationDate,
                value: _formatDateTime(_expense.date),
              ),
              _DetailRow(
                icon: AppIcons.history,
                label: l10n.recordedDate,
                value: _formatDateTime(_expense.recordedAt),
              ),
              _DetailRow(
                icon: AppIcons.profile,
                label: l10n.recordedBy,
                value: _recordedByLabel(l10n),
              ),
              _DetailRow(
                icon: AppIcons.expenses,
                label: l10n.linkedAccount,
                value: _accountName(l10n),
              ),
              _DetailRow(
                icon: AppIcons.categories,
                label: l10n.category,
                value: l10n.translateCategory(_expense.category),
              ),
              // Devise rappelée en clair uniquement quand elle est connue et
              // différente de celle du profil : sur une ligne « ordinaire », la
              // répéter n'apprendrait rien.
              if (MoneyFormatter.isForeign(_expense.currency, currency))
                _DetailRow(
                  icon: AppIcons.currencyExchange,
                  label: l10n.currency,
                  value: l10n.amountInCurrency(MoneyFormatter.display(
                      MoneyFormatter.label(_expense.currency, currency))),
                  valueColor: colorScheme.warning,
                ),
              _DetailRow(
                icon: AppIcons.note,
                label: l10n.noteLabel,
                value: (_expense.note != null && _expense.note!.trim().isNotEmpty)
                    ? _expense.note!
                    : l10n.noNote,
              ),
            ]),

            if (isScheduled) ...[
              const SizedBox(height: AppSpacing.lg),
              _buildSectionCard([
                _DetailRow(
                  icon: AppIcons.schedule,
                  label: l10n.status,
                  value: l10n.scheduledLabel,
                  // Statut « planifié » : ambre d'avertissement.
                  valueColor: colorScheme.warning,
                ),
                _DetailRow(
                  icon: AppIcons.alarm,
                  label: l10n.dueDateLabel,
                  value: _formatDateTime(_expense.reminderAt ?? _expense.date),
                ),
              ]),
            ],

            if (_expense.debtTag != null && _expense.debtTag!.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.lg),
              _buildSectionCard([
                _DetailRow(
                  icon: AppIcons.handshake,
                  label: l10n.debtTagLabel,
                  value: _expense.debtTag!,
                ),
                if (_expense.debtStatus.isNotEmpty)
                  _DetailRow(
                    icon: AppIcons.verified,
                    label: l10n.status,
                    value: _debtStatusLabel(_expense.debtStatus, l10n),
                  ),
                if (_expense.interestRate != null)
                  _DetailRow(
                    icon: AppIcons.percent,
                    label: l10n.interestRate,
                    value: '${_expense.interestRate!.toStringAsFixed(_expense.interestRate! % 1 == 0 ? 0 : 2)}%',
                  ),
                if (_expense.repaymentDuration != null)
                  _DetailRow(
                    icon: AppIcons.calendar,
                    label: l10n.duration,
                    value: _expense.durationUnit == null
                        ? '${_expense.repaymentDuration}'
                        : '${_expense.repaymentDuration} '
                            '${_durationUnitLabel(l10n, _expense.durationUnit!)}',
                  ),
                if (_expense.repaymentFrequency != null)
                  _DetailRow(
                    icon: AppIcons.repeat,
                    label: l10n.repaymentFrequency,
                    value: _frequencyLabel(l10n, _expense.repaymentFrequency!),
                  ),
                if (_expense.installmentAmount != null)
                  _DetailRow(
                    icon: AppIcons.payments,
                    label: l10n.amountPerInstallment,
                    value: MoneyFormatter.format(
                      _expense.installmentAmount!,
                      rowCurrency: _expense.currency,
                      profileCurrency: currency,
                    ),
                    valueWidget: AmountText(
                      _expense.installmentAmount!,
                      currency:
                          MoneyFormatter.label(_expense.currency, currency),
                      size: AmountSize.small,
                      decimalPlaces: 2,
                      textAlign: TextAlign.right,
                    ),
                  ),
                if (_expense.dueDate != null)
                  _DetailRow(
                    icon: AppIcons.recurring,
                    label: l10n.dueDateLabel,
                    value: _formatDateTime(_expense.dueDate!),
                  ),
              ]),
            ],

            const SizedBox(height: AppSpacing.xl),
            // Forme, hauteur et marges des boutons : celles du thème.
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _edit,
                    icon: const Icon(AppIcons.edit),
                    label: Text(l10n.modify),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _confirmDelete,
                    icon: const Icon(AppIcons.delete),
                    label: Text(l10n.delete),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: colorScheme.error,
                      side: BorderSide(
                        color: colorScheme.error.withValues(alpha: 0.5),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(AppLocalizations l10n, String currency) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final color = _isIncome ? colorScheme.income : colorScheme.expense;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // Pastille teintée, comme sur les lignes d'historique.
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Icon(
                  _isIncome ? AppIcons.arrowDown : AppIcons.arrowUp,
                  size: 20,
                  color: color,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _expense.title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${_isIncome ? l10n.income : l10n.expense} • ${l10n.translateCategory(_expense.category)}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  // Montant affiché dans la devise où il a été saisi, et non
                  // dans celle du profil : convertir ici donnerait un chiffre
                  // qui ne correspond à aucune opération réelle.
                  child: AmountText(
                    _isIncome ? _expense.amount : -_expense.amount,
                    currency: MoneyFormatter.label(_expense.currency, currency),
                    tone: _isIncome ? AmountTone.income : AmountTone.expense,
                    size: AmountSize.large,
                    signed: true,
                    decimalPlaces: 2,
                  ),
                ),
              ),
              // Marqueur visuel de devise étrangère : le code seul, noyé dans un
              // montant, ne saute pas aux yeux.
              if (MoneyFormatter.isForeign(_expense.currency, currency)) ...[
                const SizedBox(width: AppSpacing.sm),
                Icon(
                  AppIcons.currencyExchange,
                  size: 20,
                  color: colorScheme.warning,
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSharedAccountBanner(AppLocalizations l10n) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    // Bandeau informatif « compte partagé » : famille `info*`, lisible dans
    // les deux thèmes.
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: colorScheme.infoContainer,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: colorScheme.infoOutline),
      ),
      child: Row(
        children: [
          Icon(AppIcons.people, color: colorScheme.info, size: 20),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              l10n.sharedAccountOperationBy(_expense.creatorName!.trim()),
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onInfoContainer,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Carte de lignes « libellé / valeur » : filet et rayon du thème, lignes
  /// séparées par un trait aligné sur le texte.
  Widget _buildSectionCard(List<Widget> rows) {
    return Card(
      margin: EdgeInsets.zero,
      // Dates, montants, compte, note : sélectionnables à la souris sur le
      // web, pour les copier (une seule zone pour toute la carte).
      child: AppSelectable(
        child: Column(
          children: [
            for (var i = 0; i < rows.length; i++) ...[
              if (i > 0)
                const Divider(
                  height: 1,
                  indent: AppSpacing.lg + 20 + AppSpacing.md,
                ),
              rows[i],
            ],
          ],
        ),
      ),
    );
  }
}

/// Ligne « libellé / valeur » d'une carte de détail.
///
/// `AppListRow` ne convient pas ici : sa zone de droite n'est pas contrainte,
/// or la valeur peut être longue (note, nom de compte) et doit pouvoir passer
/// à la ligne.
class _DetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color? valueColor;

  /// Remplace le texte de [value] (montant mis en forme, par exemple).
  final Widget? valueWidget;

  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
    this.valueColor,
    this.valueWidget,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: scheme.onSurfaceVariant),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Flexible(
            child: valueWidget ??
                Text(
                  value,
                  textAlign: TextAlign.right,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: valueColor ?? scheme.onSurface,
                  ),
                ),
          ),
        ],
      ),
    );
  }
}
