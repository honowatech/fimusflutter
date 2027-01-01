import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:monitrack/l10n/app_localizations.dart';
import '../providers/expense_provider.dart';
import '../providers/account_provider.dart';
import '../providers/profile_provider.dart';
import '../providers/contact_provider.dart';
import '../models/expense.dart';
import '../models/contact.dart';
import 'package:intl/intl.dart';
import 'add_debt_operation_screen.dart';
import 'debt_screen.dart';
import '../utils/app_theme.dart';
import '../widgets/app_feedback.dart';
import '../utils/formatters.dart';
import '../services/exchange_rate_service.dart';
import '../widgets/app_icons.dart';
import '../widgets/amount_text.dart';
import '../widgets/app_list_row.dart';
import '../widgets/empty_state.dart';

class DebtDetailScreen extends StatefulWidget {
  final String debtTag;

  const DebtDetailScreen({super.key, required this.debtTag});

  @override
  State<DebtDetailScreen> createState() => _DebtDetailScreenState();
}

class _DebtDetailScreenState extends State<DebtDetailScreen> {
  /// Taux de change actifs, chargés une seule fois pour l'écran : ni la liste
  /// des opérations ni l'en-tête ne relisent le cache ligne par ligne.
  Map<String, double> _rates = const {};

  @override
  void initState() {
    super.initState();
    _chargerTaux();
  }

  Future<void> _chargerTaux() async {
    final rates = await ExchangeRateService().getRates();
    if (!mounted) return;
    setState(() => _rates = rates);
  }

  String _getDisplayNameForTag(String tag, List<Contact> contacts) {
    final match = contacts.firstWhere(
      (c) => c.name.toLowerCase() == tag.toLowerCase(),
      orElse: () => Contact(id: -1, name: '', email: '', userCode: ''),
    );
    return match.id != -1 ? match.displayName : tag;
  }

  Future<void> _confirmDelete(BuildContext context, ExpenseProvider provider) async {
    final l10n = AppLocalizations.of(context)!;
    // Suppression du tag **et** remboursement des comptes imputés :
    // le provider convertit chaque opération dans la devise de son
    // compte et refuse tout en bloc si un taux manque.
    final accountProvider = Provider.of<AccountProvider>(context, listen: false);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    if (!await showAppConfirm(
      context,
      title: l10n.deleteDebtConfirm,
      message: l10n.deleteDebtConfirm,
      confirmLabel: l10n.confirm,
      cancelLabel: l10n.cancel,
      destructive: true,
    )) {
      return;
    }

    final result = await provider.deleteDebtTagAndAdjustBalances(
      widget.debtTag,
      accountProvider: accountProvider,
    );

    if (!mounted) return;
    if (!result.isSuccess) {
      // Rien n'a été écrit : la dette est toujours là, on reste sur
      // l'écran et on le dit au lieu d'un faux succès silencieux.
      messenger.showAppToast(
        result.isRateUnavailable
            ? l10n.balanceRateUnavailable(
                result.missingFrom ?? '?',
                result.missingTo ?? '?',
              )
            : l10n.operationNotFound,
        kind: AppToastKind.error,
      );
      return;
    }
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final provider = Provider.of<ExpenseProvider>(context);
    final currency = Provider.of<ProfileProvider>(context).profile.currency;

    final contacts = Provider.of<ContactProvider>(context).contacts;
    final displayName = _getDisplayNameForTag(widget.debtTag, contacts);

    final balance = provider.getDebtBalance(widget.debtTag);
    final transactions = provider.getTransactionsForDebt(widget.debtTag);
    // Sort transactions chronologically (oldest first or newest first, let's do newest first)
    transactions.sort((a, b) => b.date.compareTo(a.date));

    final isDebt = balance < 0;
    final isSettled = balance == 0;

    // Solde d'en-tête : gardé dans la devise des opérations quand elles
    // s'accordent (une dette contractée en XOF se lit en XOF), ramené à la
    // devise du profil dès qu'elles en mêlent plusieurs.
    final solde = SoldeDette.calculer(
      transactions,
      profileCurrency: currency,
      activeRates: _rates,
    );
    final equivalentSolde = MoneyFormatter.isForeign(solde.devise, currency)
        // `montantProfil` est déjà dans la devise du profil : la conversion
        // est une identité, il ne reste qu'à le libeller.
        ? '≈ ${MoneyFormatter.formatConverted(
            solde.montantProfil.abs(),
            rowCurrency: currency,
            profileCurrency: currency,
            activeRates: _rates,
          )}'
        : null;

    bool isCreator = true;
    if (transactions.isNotEmpty) {
       final originalTx = transactions.last; // Oldest transaction is likely the original debt
       if (originalTx.creatorId != null && originalTx.creatorId != provider.currentUserId) {
           isCreator = false;
       }
    }

    final theme = Theme.of(context);
    final statusColor = isSettled
        ? scheme.onSurfaceVariant
        : (isDebt ? scheme.expense : scheme.income);

    return Scaffold(
      appBar: AppBar(
        title: Text(displayName),
        actions: [
          if (isCreator)
            IconButton(
              icon: const Icon(AppIcons.delete),
              tooltip: l10n.delete,
              onPressed: () => _confirmDelete(context, provider),
            ),
        ],
      ),
      body: Column(
        children: [
          // En-tête de solde : carte neutre à filet, la couleur n'est portée
          // que par le montant et le libellé d'état.
          Card(
            margin: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.sm,
              AppSpacing.lg,
              AppSpacing.sm,
            ),
            child: Container(
              padding: const EdgeInsets.all(AppSpacing.xl),
              width: double.infinity,
              child: Column(
                children: [
                  Text(
                    l10n.debtBalance,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: AmountText(
                      solde.montant.abs(),
                      currency: MoneyFormatter.label(solde.devise, currency),
                      decimalPlaces: 2,
                      size: AmountSize.large,
                      tone: isSettled
                          ? AmountTone.neutral
                          : (isDebt ? AmountTone.expense : AmountTone.income),
                    ),
                  ),
                  if (equivalentSolde != null) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      equivalentSolde,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w500,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.sm),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: AppSpacing.xs,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                    child: Text(
                      isSettled
                          ? l10n.debtBadgeSettled
                          : (isDebt ? l10n.debtKind : l10n.receivableKind),
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: statusColor,
                      ),
                    ),
                  ),
                  if (!isSettled && transactions.any((t) => t.dueDate != null && !t.isPlanned)) ...[
                    const SizedBox(height: AppSpacing.md),
                    Builder(builder: (_) {
                      final txWithDueDate = transactions.firstWhere((t) => t.dueDate != null && !t.isPlanned);
                      final dueDate = txWithDueDate.dueDate!;
                      final isOverdue = dueDate.isBefore(DateTime.now());
                      final formattedDate = DateFormat('dd/MM/yyyy').format(dueDate);
                      return _buildDueDateBadge(
                        context,
                        label: isOverdue
                            ? l10n.debtDueDateOverdue(formattedDate)
                            : l10n.debtDueDatePlanned(formattedDate),
                        icon: isOverdue ? AppIcons.warning : AppIcons.event,
                        isOverdue: isOverdue,
                      );
                    }),
                  ],
                ],
              ),
            ),
          ),

          // Transactions List
          Expanded(
            child: transactions.isEmpty
              ? EmptyState(title: l10n.noTransaction)
              : ListView.builder(
                  // Marge basse : la dernière ligne reste lisible sous le
                  // bouton flottant.
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.sm,
                    AppSpacing.lg,
                    AppSpacing.xxl * 3,
                  ),
                  itemCount: transactions.length,
                  itemBuilder: (context, index) {
                    final tx = transactions[index];
                    return _buildTransactionTile(context, tx, currency);
                  },
                ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: l10n.addOperation,
        onPressed: () async {
          final result = await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => AddDebtOperationScreen(
                initialTag: widget.debtTag,
                initialAmount: balance != 0 ? balance.abs() : null,
                initialIsIncome: balance != 0 ? balance > 0 : null,
              ),
            ),
          );
          if (result == true) {
            if (context.mounted) {
              Navigator.pop(context); // Return to DebtScreen
              DebtScreen.globalKey.currentState?.switchToHistoryTab();
            }
          }
        },
        child: const Icon(AppIcons.add),
      ),
    );
  }

  /// Pastille d'échéance : conteneur d'erreur si elle est dépassée, accent
  /// du thème sinon.
  Widget _buildDueDateBadge(
    BuildContext context, {
    required String label,
    required IconData icon,
    required bool isOverdue,
    bool compact = false,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final foreground =
        isOverdue ? scheme.onErrorContainer : scheme.onPrimaryContainer;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? AppSpacing.sm : AppSpacing.md,
        vertical: compact ? 2 : AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: isOverdue ? scheme.errorContainer : scheme.primaryContainer,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: compact ? 12 : 16, color: foreground),
          const SizedBox(width: AppSpacing.xs),
          Flexible(
            child: Text(
              label,
              style: (compact
                      ? theme.textTheme.labelSmall
                      : theme.textTheme.labelMedium)
                  ?.copyWith(fontWeight: FontWeight.w600, color: foreground),
            ),
          ),
        ],
      ),
    );
  }

  /// Étiquette pleine d'une ligne d'opération (« Mémo », « Échéance prévue »).
  Widget _buildTag(
    BuildContext context,
    String label, {
    required Color background,
    required Color foreground,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 2),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Text(
        label,
        style: Theme.of(context)
            .textTheme
            .labelSmall
            ?.copyWith(color: foreground),
      ),
    );
  }

  Widget _buildTransactionTile(BuildContext context, Expense op, String currency) {
    final l10n = AppLocalizations.of(context)!;
    final isIncome = op.type == 'income';
    final isPlanned = op.isPlanned;

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final amountColor = isPlanned
        ? scheme.onSurfaceVariant
        : (isIncome ? scheme.income : scheme.expense);
    final dateFormat = DateFormat('dd/MM/yyyy HH:mm');
    final hasCreator = op.creatorName != null && op.creatorName!.isNotEmpty;
    final dueDate = isPlanned ? null : op.dueDate;
    final isOverdue = dueDate != null && dueDate.isBefore(DateTime.now());

    final badges = <Widget>[
      if (isPlanned)
        _buildTag(
          context,
          l10n.expectedDueDate,
          background: scheme.infoContainer,
          foreground: scheme.onInfoContainer,
        )
      else ...[
        if (dueDate != null)
          _buildDueDateBadge(
            context,
            label: l10n.debtDueDateValue(DateFormat('dd/MM/yyyy').format(dueDate)),
            icon: isOverdue ? AppIcons.error : AppIcons.event,
            isOverdue: isOverdue,
            compact: true,
          ),
        if (!op.isLinkedToCashFlow)
          _buildTag(
            context,
            l10n.memo,
            background: scheme.warningContainer,
            foreground: scheme.onWarningContainer,
          ),
      ],
    ];

    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: AppListRow(
        icon: isPlanned
            ? AppIcons.schedule
            : (isIncome ? AppIcons.arrowDown : AppIcons.arrowUp),
        iconColor: amountColor,
        title: op.title,
        subtitle: dateFormat.format(op.date),
        footer: (badges.isNotEmpty || hasCreator)
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (badges.isNotEmpty)
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: badges,
                    ),
                  if (hasCreator)
                    Padding(
                      padding: EdgeInsets.only(
                        top: badges.isNotEmpty ? AppSpacing.xs : 0,
                      ),
                      child: Text(
                        l10n.createdBy(op.creatorName!),
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontStyle: FontStyle.italic,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                ],
              )
            : null,
        trailing: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            // Opération isolée : dans sa devise de saisie, pas dans celle du
            // profil. Une échéance prévue reste neutre et sans signe.
            AmountText(
              isPlanned || isIncome ? op.amount : -op.amount,
              currency: MoneyFormatter.label(op.currency, currency),
              decimalPlaces: 2,
              signed: !isPlanned,
              tone: isPlanned
                  ? AmountTone.neutral
                  : (isIncome ? AmountTone.income : AmountTone.expense),
            ),
            if (MoneyFormatter.isForeign(op.currency, currency))
              Text(
                '≈ ${MoneyFormatter.formatConverted(
                  op.amount,
                  rowCurrency: op.currency,
                  profileCurrency: currency,
                  activeRates: _rates,
                )}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
