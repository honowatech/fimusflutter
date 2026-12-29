import 'package:flutter/material.dart';
import 'package:monitrack/l10n/app_localizations.dart';
import 'package:provider/provider.dart';

import '../../providers/account_provider.dart';
import '../../providers/expense_provider.dart';
import '../../providers/profile_provider.dart';
import '../../utils/app_theme.dart';
import '../../utils/formatters.dart';
import '../../widgets/amount_text.dart';
import '../scheduled_expenses_screen.dart';
import 'currency_display.dart';
import 'expense_chart_section.dart';
import 'expense_category_filter.dart';
import 'expense_date_filters.dart';
import 'expense_filter_bar.dart';
import '../../widgets/app_icons.dart';

/// Onglet « Tableau de bord » : totaux de la période, rappel des dépenses
/// programmées et graphique.
class ExpenseDashboardTab extends StatelessWidget {
  const ExpenseDashboardTab({
    super.key,
    required this.periodFilter,
    required this.customDateRange,
    required this.typeFilter,
    required this.selectedCategories,
    required this.isBarChart,
    required this.onPeriodChanged,
    required this.onCustomDateTap,
    required this.onTypeChanged,
    required this.onCategoriesChanged,
    required this.onChartTypeChanged,
  });

  final String periodFilter;
  final DateTimeRange? customDateRange;
  final String typeFilter;

  /// `null` = toutes les catégories sélectionnées.
  final Set<String>? selectedCategories;
  final bool isBarChart;
  final ValueChanged<String> onPeriodChanged;
  final VoidCallback onCustomDateTap;
  final ValueChanged<String> onTypeChanged;
  final ValueChanged<Set<String>?> onCategoriesChanged;
  final ValueChanged<bool> onChartTypeChanged;

  @override
  Widget build(BuildContext context) => ExchangeRatesBuilder(
        // Taux chargés une seule fois pour tout l'onglet : les totaux et les
        // séries du graphique sont des agrégats, ils mêlent les devises.
        builder: _buildDashboard,
      );

  Widget _buildDashboard(BuildContext context, Map<String, double> rates) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    // Abonnement limité à cet onglet : une notification d'ExpenseProvider ne
    // reconstruit plus les 4 onglets.
    final expenseProvider = context.watch<ExpenseProvider>();
    final currency = context.select<ProfileProvider, String>((p) => p.profile.currency);

    final range = expenseRangeFor(
      periodFilter: periodFilter,
      customDateRange: customDateRange,
    );

    final allDashboardExpenses = expenseProvider.getFilteredExpenses(range.start, range.end);
    final categoryFilter = selectedCategories;
    final dashboardExpenses = categoryFilter == null
        ? allDashboardExpenses
        : allDashboardExpenses.where((e) => categoryFilter.contains(e.category)).toList();

    // Agrégats : chaque ligne est convertie dans la devise du profil **avant**
    // la somme. Additionner des montants de devises différentes ne produit pas
    // un total mal libellé, mais un total faux.
    final totalExpense = sumConverted(
      dashboardExpenses.where((e) => e.type == 'expense'),
      profileCurrency: currency,
      activeRates: rates,
    );
    final totalIncome = sumConverted(
      dashboardExpenses.where((e) => e.type == 'income'),
      profileCurrency: currency,
      activeRates: rates,
    );

    final showIncome = typeFilter == 'all' || typeFilter == 'income';
    final showExpense = typeFilter == 'all' || typeFilter == 'expense';

    final incomeCard = _TotalCard(
      icon: AppIcons.arrowDown,
      label: l10n.incomes,
      total: totalIncome,
      currency: currency,
      tone: AmountTone.income,
    );

    final expenseCard = _TotalCard(
      icon: AppIcons.arrowUp,
      label: l10n.expenses,
      total: totalExpense,
      currency: currency,
      tone: AmountTone.expense,
    );

    return RefreshIndicator(
      onRefresh: () => expenseProvider.syncAndReloadAll(
          accountProvider: context.read<AccountProvider>()),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ExpenseFilterBar(
              periodFilter: periodFilter,
              customDateRange: customDateRange,
              typeFilter: typeFilter,
              onPeriodChanged: onPeriodChanged,
              onCustomDateTap: onCustomDateTap,
              onTypeChanged: onTypeChanged,
              categoryFilter: ExpenseCategoryFilterButton(
                categories: availableExpenseCategories(expenseProvider, typeFilter),
                selected: selectedCategories,
                onApply: onCategoriesChanged,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            if (expenseProvider.upcomingScheduledExpensesCount > 0) ...[
              Material(
                color: colorScheme.warningContainer,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  side: BorderSide(color: colorScheme.warningOutline),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const ScheduledExpensesScreen()),
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.lg,
                      vertical: AppSpacing.md,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          AppIcons.schedule,
                          size: 20,
                          color: colorScheme.onWarningContainer,
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Text(
                            l10n.upcomingScheduledExpenses(expenseProvider.upcomingScheduledExpensesCount),
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: colorScheme.onWarningContainer,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Icon(
                          AppIcons.chevron,
                          size: 20,
                          color: colorScheme.onWarningContainer,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            Row(
              children: [
                if (showIncome) Expanded(child: incomeCard),
                if (showIncome && showExpense) const SizedBox(width: AppSpacing.md),
                if (showExpense) Expanded(child: expenseCard),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            // Graphique dans une carte à filet, comme les totaux.
            _DashboardCard(
              child: ExpenseChartSection(
                range: range,
                expenses: dashboardExpenses,
                currency: currency,
                activeRates: rates,
                showIncome: showIncome,
                showExpense: showExpense,
                isBarChart: isBarChart,
                onChartTypeChanged: onChartTypeChanged,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Carte du tableau de bord : surface neutre détachée du fond par un filet,
/// sans ombre.
class _DashboardCard extends StatelessWidget {
  const _DashboardCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: child,
    );
  }
}

/// Total de la période (revenus ou dépenses) : pastille d'icône teintée,
/// libellé atténué et montant coloré selon [tone].
class _TotalCard extends StatelessWidget {
  const _TotalCard({
    required this.icon,
    required this.label,
    required this.total,
    required this.currency,
    required this.tone,
  });

  final IconData icon;
  final String label;
  final ConvertedTotal total;
  final String currency;
  final AmountTone tone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tint = tone == AmountTone.income ? scheme.income : scheme.expense;

    return _DashboardCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: tint.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Icon(icon, color: tint, size: 16),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  label,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w500,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            // « ≈ » : le total résulte d'une conversion (même convention
            // que `formatAggregate`).
            child: AmountText(
              total.amount,
              currency: MoneyFormatter.label(currency, currency),
              tone: tone,
              size: AmountSize.large,
              approximate: total.converted,
            ),
          ),
        ],
      ),
    );
  }
}
