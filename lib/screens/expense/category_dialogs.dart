import 'package:flutter/material.dart';
import 'package:monitrack/l10n/app_localizations.dart';

import '../../providers/expense_provider.dart';
import '../../utils/translation_helper.dart';

/// Dialogue de création d'une catégorie (dépense ou revenu).
void showAddCategoryDialog(
  BuildContext context,
  ExpenseProvider provider, {
  bool isIncome = false,
}) {
  final l10n = AppLocalizations.of(context)!;
  String name = '';
  void submit(BuildContext ctx) {
    if (name.trim().isEmpty) return;
    provider.addCategory(name.trim(), isIncome: isIncome);
    Navigator.pop(ctx);
  }

  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(isIncome ? l10n.addIncomeCategory : l10n.addExpenseCategory),
      content: TextFormField(
        autofocus: true,
        onChanged: (val) => name = val,
        onFieldSubmitted: (_) => submit(ctx),
        decoration: InputDecoration(labelText: l10n.categoryName),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text(l10n.cancel)),
        TextButton(
          onPressed: () => submit(ctx),
          child: Text(l10n.add),
        ),
      ],
    ),
  );
}

/// Confirmation avant suppression d'une catégorie.
void showDeleteCategoryDialog(
  BuildContext context,
  ExpenseProvider provider,
  String category, {
  bool isIncome = false,
}) {
  final l10n = AppLocalizations.of(context)!;
  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(l10n.deleteCategoryTitle),
      content: Text(l10n.deleteCategoryConfirm(l10n.translateCategory(category))),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text(l10n.cancel)),
        TextButton(
          onPressed: () {
            provider.deleteCategory(category, isIncome: isIncome);
            Navigator.pop(ctx);
          },
          child: Text(
            l10n.delete,
            style: TextStyle(color: Theme.of(ctx).colorScheme.error),
          ),
        ),
      ],
    ),
  );
}

/// Dialogue de renommage d'une catégorie existante.
void showEditCategoryDialog(
  BuildContext context,
  ExpenseProvider provider,
  String oldCategory, {
  bool isIncome = false,
}) {
  final l10n = AppLocalizations.of(context)!;
  String name = oldCategory;
  void submit(BuildContext ctx) {
    if (name.trim().isEmpty) return;
    if (name.trim() != oldCategory) {
      provider.updateCategory(oldCategory, name.trim(), isIncome: isIncome);
    }
    Navigator.pop(ctx);
  }

  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(l10n.categoryName),
      content: TextFormField(
        initialValue: oldCategory,
        autofocus: true,
        onChanged: (val) => name = val,
        onFieldSubmitted: (_) => submit(ctx),
        decoration: InputDecoration(labelText: l10n.categoryName),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text(l10n.cancel)),
        TextButton(
          onPressed: () => submit(ctx),
          child: Text(l10n.save),
        ),
      ],
    ),
  );
}
