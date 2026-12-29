import 'package:flutter/material.dart';
import 'package:monitrack/l10n/app_localizations.dart';
import 'package:provider/provider.dart';

import '../../providers/expense_provider.dart';
import '../../utils/app_theme.dart';
import '../../utils/translation_helper.dart';
import '../../widgets/app_feedback.dart';
import 'category_dialogs.dart';
import '../../widgets/app_icons.dart';
import '../../widgets/app_list_row.dart';
import '../../widgets/app_pickers.dart';
import '../../widgets/section_header.dart';

/// Onglet « Catégories » : liste des catégories de dépenses ou de revenus.
class ExpenseCategoriesTab extends StatelessWidget {
  const ExpenseCategoriesTab({
    super.key,
    required this.categoryTypeFilter,
    required this.onCategoryTypeChanged,
  });

  final String categoryTypeFilter;
  final ValueChanged<String> onCategoryTypeChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    // Abonnement limité à cet onglet.
    final expenseProvider = context.watch<ExpenseProvider>();
    final categories = categoryTypeFilter == 'income'
        ? expenseProvider.incomeCategories
        : expenseProvider.expenseCategories;

    return Column(
      children: [
        SectionHeader(
          categoryTypeFilter == 'income' ? l10n.incomeCategories : l10n.expenseCategories,
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.sm,
            AppSpacing.sm,
            AppSpacing.xs,
          ),
          trailing: AppSelectPill<String>(
            value: categoryTypeFilter,
            title: l10n.typeLabel,
            options: [
              AppSelectOption(value: 'expense', label: l10n.expenses),
              AppSelectOption(value: 'income', label: l10n.incomes),
            ],
            onChanged: onCategoryTypeChanged,
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () async {
              await context.read<ExpenseProvider>().loadData();
            },
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              itemCount: categories.length,
              itemBuilder: (context, index) {
                final cat = categories[index];
                final scheme = Theme.of(context).colorScheme;
                return AppListRow(
                  icon: AppIcons.category,
                  title: l10n.translateCategory(cat),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: l10n.modify,
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.all(AppSpacing.sm),
                        constraints: const BoxConstraints(),
                        iconSize: 20,
                        // Bleu d'action : voir accounts_tab.dart, `info` garde
                        // la teinte bleue et reste lisible en sombre.
                        icon: Icon(AppIcons.edit, color: scheme.info),
                        onPressed: () {
                          if (cat == 'Autre') {
                            showAppToast(context, l10n.cannotDeleteOther);
                            return;
                          }
                          showEditCategoryDialog(
                            context,
                            expenseProvider,
                            cat,
                            isIncome: categoryTypeFilter == 'income',
                          );
                        },
                      ),
                      IconButton(
                        tooltip: l10n.delete,
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.all(AppSpacing.sm),
                        constraints: const BoxConstraints(),
                        iconSize: 20,
                        icon: Icon(AppIcons.delete, color: scheme.error),
                        onPressed: () {
                          if (cat == 'Autre') {
                            showAppToast(context, l10n.cannotDeleteOther);
                            return;
                          }
                          showDeleteCategoryDialog(
                            context,
                            expenseProvider,
                            cat,
                            isIncome: categoryTypeFilter == 'income',
                          );
                        },
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
