import 'package:flutter/material.dart';
import 'package:monitrack/l10n/app_localizations.dart';
import 'package:provider/provider.dart';

import '../../models/expense.dart';
import '../../providers/profile_provider.dart';
import '../../utils/app_theme.dart';
import '../../utils/formatters.dart';
import '../../utils/translation_helper.dart';
import '../add_expense_screen.dart';
import '../add_scheduled_expense_screen.dart';
import 'expense_delete_dialogs.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/app_icons.dart';
import '../../widgets/app_list_row.dart';

/// Feuille d'actions (appui long) d'une dépense programmée : modifier /
/// annuler.
void showScheduledExpenseActionBottomSheet(BuildContext context, Expense expense) {
  final l10n = AppLocalizations.of(context)!;
  final theme = Theme.of(context);
  final currency = Provider.of<ProfileProvider>(context, listen: false).profile.currency;
  final reminderAt = (expense.reminderAt ?? expense.date).toLocal();

  showModalBottomSheet(
    context: context,
    // Contenu défilant : tient aussi sur petit écran ou en grande police.
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) {
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Rappel de l'échéance concernée.
              AppListRow(
                icon: AppIcons.schedule,
                iconColor: theme.colorScheme.warning,
                title: expense.title,
                subtitle:
                    '${l10n.translateCategory(expense.category)} • ${l10n.scheduledOn(reminderAt.formatDayMonthYear())}',
                // Opération isolée : affichée dans la devise où elle a été
                // saisie, jamais convertie.
                trailing: AmountText(
                  -expense.amount,
                  currency: MoneyFormatter.label(expense.currency, currency),
                  color: theme.colorScheme.warning,
                ),
              ),
              const Divider(),
              AppListRow(
                icon: AppIcons.edit,
                title: l10n.modify,
                subtitle: l10n.editScheduledExpense,
                showChevron: false,
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => AddScheduledExpenseScreen(initialExpense: expense),
                    ),
                  );
                },
              ),
              AppListRow(
                icon: AppIcons.delete,
                title: l10n.delete,
                subtitle: l10n.cancelScheduledExpense,
                destructive: true,
                showChevron: false,
                onTap: () {
                  Navigator.pop(ctx);
                  confirmDeleteScheduledExpense(context, expense);
                },
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// Feuille d'actions (appui long) d'une opération : modifier / supprimer.
void showExpenseActionBottomSheet(BuildContext context, Expense transaction) {
  final l10n = AppLocalizations.of(context)!;
  final isIncome = transaction.type == 'income';
  final currency = Provider.of<ProfileProvider>(context, listen: false).profile.currency;
  final theme = Theme.of(context);

  showModalBottomSheet(
    context: context,
    // Contenu défilant : tient aussi sur petit écran ou en grande police.
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) {
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Rappel de l'opération concernée.
              AppListRow(
                icon: isIncome ? AppIcons.arrowDown : AppIcons.arrowUp,
                iconColor: isIncome
                    ? theme.colorScheme.income
                    : theme.colorScheme.expense,
                title: transaction.title,
                subtitle:
                    '${l10n.translateCategory(transaction.category)} • ${transaction.date.toLocal().formatDayMonthYear()}',
                // Opération isolée : devise de la ligne, pas celle du profil.
                trailing: AmountText(
                  isIncome ? transaction.amount : -transaction.amount,
                  currency:
                      MoneyFormatter.label(transaction.currency, currency),
                  tone: isIncome ? AmountTone.income : AmountTone.expense,
                  signed: true,
                ),
              ),
              const Divider(),
              // Option Modifier
              AppListRow(
                icon: AppIcons.edit,
                title: l10n.modify,
                subtitle: isIncome ? l10n.editIncome : l10n.editExpense,
                showChevron: false,
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => AddExpenseScreen(
                        expenseToEdit: transaction,
                        isIncome: isIncome,
                      ),
                    ),
                  );
                },
              ),
              // Option Supprimer
              AppListRow(
                icon: AppIcons.delete,
                title: l10n.delete,
                subtitle: l10n.deleteEntryConfirm,
                destructive: true,
                showChevron: false,
                onTap: () {
                  Navigator.pop(ctx);
                  confirmDeleteExpense(context, transaction);
                },
              ),
            ],
          ),
        ),
      );
    },
  );
}
