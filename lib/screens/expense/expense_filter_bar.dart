import 'package:flutter/material.dart';
import 'package:monitrack/l10n/app_localizations.dart';

import '../../utils/app_theme.dart';
import 'expense_date_filters.dart';
import '../../widgets/app_icons.dart';
import '../../widgets/app_pickers.dart';

/// Barre de filtres (période + type + catégories) partagée par les onglets
/// Tableau de bord et Historique.
class ExpenseFilterBar extends StatelessWidget {
  const ExpenseFilterBar({
    super.key,
    required this.periodFilter,
    required this.customDateRange,
    required this.typeFilter,
    required this.onPeriodChanged,
    required this.onCustomDateTap,
    required this.onTypeChanged,
    this.showAllOption = true,
    this.showScheduledOption = false,
    this.showPeriodFilter = true,
    this.categoryFilter,
  });

  final String periodFilter;
  final DateTimeRange? customDateRange;
  final String typeFilter;
  final ValueChanged<String> onPeriodChanged;
  final VoidCallback onCustomDateTap;
  final ValueChanged<String> onTypeChanged;
  final bool showAllOption;
  final bool showScheduledOption;
  final bool showPeriodFilter;
  final Widget? categoryFilter;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: constraints.maxWidth),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                if (showPeriodFilter)
                  Row(
                    children: [
                      AppSelectPill<String>(
                        value: periodFilter,
                        title: l10n.selectPeriod,
                        options: [
                          AppSelectOption(value: '7days', label: l10n.last7Days),
                          AppSelectOption(value: '30days', label: l10n.period30Days),
                          AppSelectOption(value: 'last_month', label: lastMonthLabel(context)),
                          AppSelectOption(value: 'custom', label: l10n.periodCustom),
                        ],
                        onChanged: (val) {
                          if (val == 'custom') {
                            onCustomDateTap();
                          } else {
                            onPeriodChanged(val);
                          }
                        },
                      ),
                      if (periodFilter == 'custom' && customDateRange != null) ...[
                        const SizedBox(width: AppSpacing.xs),
                        InkWell(
                          onTap: onCustomDateTap,
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.sm,
                              vertical: AppSpacing.xs,
                            ),
                            decoration: BoxDecoration(
                              color: scheme.primary.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(AppRadius.sm),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(AppIcons.calendarEdit, size: 14, color: scheme.primary),
                                const SizedBox(width: AppSpacing.xs),
                                Text(
                                  '${customDateRange!.start.day.toString().padLeft(2, '0')}/${customDateRange!.start.month.toString().padLeft(2, '0')} - ${customDateRange!.end.day.toString().padLeft(2, '0')}/${customDateRange!.end.month.toString().padLeft(2, '0')}',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: scheme.primary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AppSelectPill<String>(
                      value: typeFilter,
                      title: l10n.typeLabel,
                      options: [
                        if (showAllOption) AppSelectOption(value: 'all', label: l10n.typeLabel),
                        AppSelectOption(value: 'expense', label: l10n.expenses),
                        AppSelectOption(value: 'income', label: l10n.incomes),
                        if (showScheduledOption) AppSelectOption(value: 'scheduled', label: l10n.scheduledLabel),
                      ],
                      onChanged: onTypeChanged,
                    ),
                    if (categoryFilter != null) ...[
                      const SizedBox(width: AppSpacing.sm),
                      categoryFilter!,
                    ],
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
