import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:monitrack/l10n/app_localizations.dart';
import '../providers/expense_provider.dart';
import '../providers/account_provider.dart';
import '../providers/profile_provider.dart';
import '../utils/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/translation_helper.dart';
import '../widgets/amount_text.dart';
import '../widgets/app_feedback.dart';
import '../widgets/app_list_row.dart';
import '../widgets/empty_state.dart';
import '../models/expense.dart';
import 'add_scheduled_expense_screen.dart';
import '../widgets/app_icons.dart';

/// Écran ouvert au tap sur la notification d'échéance d'une dépense programmée.
/// Permet de Confirmer (→ dépense réelle), Modifier (→ formulaire pré-rempli)
/// ou Annuler (→ suppression de la programmation).
class ScheduledExpenseReviewScreen extends StatefulWidget {
  final String expenseId;

  const ScheduledExpenseReviewScreen({super.key, required this.expenseId});

  @override
  State<ScheduledExpenseReviewScreen> createState() => _ScheduledExpenseReviewScreenState();
}

class _ScheduledExpenseReviewScreenState extends State<ScheduledExpenseReviewScreen> {
  bool _processing = false;

  Future<void> _confirm() async {
    if (_processing) return;
    setState(() => _processing = true);
    final l10n = AppLocalizations.of(context)!;
    final expenseProvider = Provider.of<ExpenseProvider>(context, listen: false);
    final accountProvider = Provider.of<AccountProvider>(context, listen: false);

    final ok = await expenseProvider.confirmScheduledExpense(widget.expenseId);
    // Le solde a été modifié en base dans la transaction : on rafraîchit les comptes
    await accountProvider.loadData();

    if (!mounted) return;
    setState(() => _processing = false);
    showAppToast(context, ok ? l10n.scheduledExpenseConfirmed : l10n.scheduledExpensesEmpty);
    if (ok) Navigator.pop(context);
  }

  Future<void> _cancel() async {
    if (_processing) return;
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showAppConfirm(
      context,
      title: l10n.cancelScheduledExpenseTitle,
      message: l10n.cancelScheduledExpenseBody,
      confirmLabel: l10n.delete,
      destructive: true,
    );
    if (!confirmed || !mounted) return;

    setState(() => _processing = true);
    final expenseProvider = Provider.of<ExpenseProvider>(context, listen: false);
    final ok = await expenseProvider.cancelScheduledExpense(widget.expenseId);
    if (!mounted) return;
    setState(() => _processing = false);
    showAppToast(context, ok ? l10n.scheduledExpenseCancelled : l10n.scheduledExpensesEmpty);
    if (ok) Navigator.pop(context);
  }

  void _edit(Expense expense) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => AddScheduledExpenseScreen(initialExpense: expense)),
    );
  }

  String _formatDate(DateTime dt) => dt.formatDayMonthYear();

  String _formatTime(DateTime dt) =>
      '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';

  String _countdownLabel(DateTime reminder, AppLocalizations l10n) {
    final now = DateTime.now();
    if (reminder.isBefore(now)) return l10n.scheduledOn('${_formatDate(reminder)} ${_formatTime(reminder)}');
    if (reminder.day == now.day && reminder.month == now.month && reminder.year == now.year) {
      return l10n.scheduledTodayAt(_formatTime(reminder));
    }
    final days = DateTime(reminder.year, reminder.month, reminder.day)
        .difference(DateTime(now.year, now.month, now.day))
        .inDays;
    return l10n.scheduledInDays(days);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final expenseProvider = Provider.of<ExpenseProvider>(context);
    final currency = Provider.of<ProfileProvider>(context).profile.currency;

    Expense? expense;
    for (final e in expenseProvider.expenses) {
      if (e.id == widget.expenseId) {
        expense = e;
        break;
      }
    }

    return Scaffold(
      appBar: AppBar(title: Text(l10n.scheduledExpense)),
      body: expense == null
          ? EmptyState(
              icon: AppIcons.eventBusy,
              title: l10n.scheduledExpensesEmpty,
              actionLabel: l10n.cancel,
              onAction: () => Navigator.pop(context),
            )
          : _buildContent(context, l10n, expense, currency),
    );
  }

  Widget _buildContent(BuildContext context, AppLocalizations l10n, Expense expense, String currency) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final accountProvider = Provider.of<AccountProvider>(context);
    final account = expense.accountId != null
        ? accountProvider.accounts.where((a) => a.id == expense.accountId).firstOrNull
        : null;
    final reminderAt = expense.reminderAt ?? expense.date;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: AppSpacing.lg),
          Center(
            child: Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: scheme.warningContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(
                AppIcons.schedule,
                size: 32,
                color: scheme.onWarningContainer,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            expense.title,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: AppSpacing.sm),
          AmountText(
            expense.amount,
            currency: currency,
            tone: AmountTone.expense,
            size: AmountSize.large,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.xl),
          Card(
            margin: EdgeInsets.zero,
            child: Column(
              children: [
                _buildDetailTile(
                  icon: AppIcons.label,
                  label: l10n.category,
                  value: l10n.translateCategory(expense.category),
                ),
                if (account != null)
                  _buildDetailTile(
                    icon: AppIcons.expenses,
                    label: l10n.linkedAccountOptional,
                    value: account.name.isNotEmpty ? account.name : l10n.untitled,
                  ),
                _buildDetailTile(
                  icon: AppIcons.event,
                  label: l10n.dateAndTime,
                  value: '${_formatDate(reminderAt)} à ${_formatTime(reminderAt)}',
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: scheme.warningContainer,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: scheme.warningOutline),
            ),
            child: Row(
              children: [
                Icon(
                  AppIcons.timer,
                  size: 20,
                  color: scheme.onWarningContainer,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    _countdownLabel(reminderAt, l10n),
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: scheme.onWarningContainer,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          // Action principale : bouton plein du thème (accent), comme sur les
          // autres écrans, plutôt qu'un vert codé en dur.
          ElevatedButton.icon(
            onPressed: _processing ? null : _confirm,
            icon: const Icon(AppIcons.success),
            label: Text(l10n.confirmExpense),
          ),
          const SizedBox(height: AppSpacing.md),
          OutlinedButton.icon(
            onPressed: _processing ? null : () => _edit(expense),
            icon: const Icon(AppIcons.edit),
            label: Text(l10n.modify),
          ),
          const SizedBox(height: AppSpacing.sm),
          TextButton.icon(
            onPressed: _processing ? null : _cancel,
            style: TextButton.styleFrom(foregroundColor: scheme.error),
            icon: const Icon(AppIcons.close),
            label: Text(l10n.cancelScheduledExpense),
          ),
        ],
      ),
    );
  }

  /// Ligne de détail : seule la valeur est affichée, [label] sert de libellé
  /// d'accessibilité.
  Widget _buildDetailTile({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Semantics(
      label: label,
      child: AppListRow(
        icon: icon,
        iconColor: Theme.of(context).colorScheme.onSurfaceVariant,
        title: value,
      ),
    );
  }
}
