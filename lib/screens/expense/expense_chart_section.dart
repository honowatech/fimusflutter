import 'package:flutter/material.dart';
import 'package:monitrack/l10n/app_localizations.dart';

import '../../models/expense.dart';
import '../../utils/app_theme.dart';
import '../../utils/formatters.dart';
import 'expense_bar_chart.dart';
import 'expense_chart_data.dart';
import 'expense_line_chart.dart';
import '../../widgets/app_icons.dart';
import '../../widgets/empty_state.dart';

/// Section « graphique » du tableau de bord : bascule barres/courbes,
/// graphique et légende.
class ExpenseChartSection extends StatelessWidget {
  const ExpenseChartSection({
    super.key,
    required this.range,
    required this.expenses,
    required this.currency,
    required this.activeRates,
    required this.showIncome,
    required this.showExpense,
    required this.isBarChart,
    required this.onChartTypeChanged,
  });

  final DateTimeRange range;
  final List<Expense> expenses;
  final String currency;

  /// Taux de change de l'écran, récupérés une seule fois : les séries sont des
  /// agrégats, elles mêlent les devises des opérations.
  final Map<String, double> activeRates;
  final bool showIncome;
  final bool showExpense;
  final bool isBarChart;
  final ValueChanged<bool> onChartTypeChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    final dailyData = aggregateDailyData(
      expenses,
      range,
      profileCurrency: currency,
      activeRates: activeRates,
    );
    // Au moins une opération dans une devise étrangère : les points tracés
    // résultent d'une conversion, les infobulles le signalent.
    final converted =
        expenses.any((e) => MoneyFormatter.isForeign(e.currency, currency));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            _ChartToggleButton(
              icon: AppIcons.barChart,
              label: l10n.chartBars,
              isActive: isBarChart,
              onTap: () => onChartTypeChanged(true),
            ),
            const SizedBox(width: AppSpacing.xs),
            _ChartToggleButton(
              icon: AppIcons.lineChart,
              label: l10n.chartLines,
              isActive: !isBarChart,
              onTap: () => onChartTypeChanged(false),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        SizedBox(
          height: 220,
          child: dailyData.isEmpty
              ? EmptyState(
                  icon: AppIcons.barChart,
                  title: l10n.noOperationPeriod,
                  compact: true,
                )
              : isBarChart
                  ? buildExpenseBarChart(
                      dailyData, showIncome, showExpense, currency, colorScheme,
                      converted: converted)
                  : buildExpenseLineChart(
                      dailyData, showIncome, showExpense, currency, colorScheme,
                      converted: converted),
        ),
        if (dailyData.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          // `Wrap` : en grande police, la seconde entrée passe à la ligne.
          Wrap(
            alignment: WrapAlignment.center,
            spacing: AppSpacing.lg,
            runSpacing: AppSpacing.xs,
            children: [
              if (showIncome)
                _LegendItem(color: colorScheme.income, label: l10n.incomes),
              if (showExpense)
                _LegendItem(color: colorScheme.expense, label: l10n.expenses),
            ],
          ),
        ],
      ],
    );
  }
}

/// Entrée de légende : pastille de couleur et libellé atténué.
class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: AppSpacing.sm),
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _ChartToggleButton extends StatelessWidget {
  const _ChartToggleButton({
    required this.icon,
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.sm),
        decoration: BoxDecoration(
          color: isActive
              ? scheme.primary.withValues(alpha: 0.12)
              // `Colors.transparent` : état inactif neutre, valide dans les
              // deux thèmes (la surface réelle transparaît).
              : Colors.transparent,
          borderRadius: BorderRadius.circular(AppRadius.sm),
          border: Border.all(
            color: isActive ? scheme.primary : scheme.outlineVariant,
          ),
        ),
        child: Icon(
          icon,
          semanticLabel: label,
          size: 20,
          color: isActive ? scheme.primary : scheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
