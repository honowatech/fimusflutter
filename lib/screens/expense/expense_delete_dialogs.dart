import 'package:flutter/material.dart';
import 'package:monitrack/l10n/app_localizations.dart';
import 'package:provider/provider.dart';

import '../../models/expense.dart';
import '../../providers/account_provider.dart';
import '../../providers/expense_provider.dart';
import '../../widgets/app_feedback.dart';

/// Confirmation d'annulation d'une dépense programmée.
Future<void> confirmDeleteScheduledExpense(BuildContext context, Expense expense) async {
  final l10n = AppLocalizations.of(context)!;
  final provider = Provider.of<ExpenseProvider>(context, listen: false);

  if (!await showAppConfirm(
    context,
    title: l10n.cancelScheduledExpenseTitle,
    message: l10n.cancelScheduledExpenseBody,
    confirmLabel: l10n.delete,
    cancelLabel: l10n.cancel,
    destructive: true,
  )) {
    return;
  }
  await provider.deleteExpense(expense.id);
}

/// Confirmation de suppression d'une opération : la suppression et le
/// réajustement du solde sont délégués à [ExpenseProvider], qui les exécute
/// dans une seule transaction.
Future<void> confirmDeleteExpense(BuildContext context, Expense transaction) async {
  final l10n = AppLocalizations.of(context)!;
  final provider = Provider.of<ExpenseProvider>(context, listen: false);
  final accountProvider = Provider.of<AccountProvider>(context, listen: false);

  if (!await showAppConfirm(
    context,
    title: l10n.deleteEntryConfirm,
    message: l10n.deleteEntryWarning,
    confirmLabel: l10n.delete,
    cancelLabel: l10n.cancel,
    destructive: true,
  )) {
    return;
  }
  await provider.deleteExpenseAndAdjustBalance(
    transaction,
    accountProvider: accountProvider,
  );
}
