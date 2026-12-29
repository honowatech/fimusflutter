import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../utils/app_theme.dart';
import 'currency_display.dart';
import 'expense_chart_data.dart';

/// Histogramme revenus / dépenses du tableau de bord.
///
/// [data] contient déjà des montants ramenés à [currency] par
/// [aggregateDailyData] ; [converted] dit si une conversion a eu lieu, pour que
/// l'infobulle n'annonce pas un chiffre exact qui ne l'est pas.
Widget buildExpenseBarChart(
    List<Map<String, dynamic>> data, bool showIncome, bool showExpense, String currency,
    ColorScheme colorScheme, {bool converted = false}) {
  double maxY = 0;
  for (final d in data) {
    if (showIncome) maxY = max(maxY, (d['income'] as double));
    if (showExpense) maxY = max(maxY, (d['expense'] as double));
  }
  if (maxY == 0) maxY = 100;
  maxY = maxY * 1.2;

  final barWidth = data.length <= 7 ? 12.0 : (data.length <= 14 ? 8.0 : 6.0);

  return BarChart(
    BarChartData(
      alignment: BarChartAlignment.spaceAround,
      maxY: maxY,
      barTouchData: BarTouchData(
        enabled: true,
        touchTooltipData: BarTouchTooltipData(
          // Infobulle en surface inversée (sombre en clair, claire en
          // sombre) avec son texte assorti : le signe `+`/`-` distingue
          // revenus et dépenses, sans couleur qui suppose un fond donné.
          getTooltipColor: (_) => colorScheme.inverseSurface,
          tooltipPadding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.xs,
          ),
          tooltipMargin: AppSpacing.sm,
          getTooltipItem: (group, groupIndex, rod, rodIndex) {
            final d = data[group.x.toInt()];
            final isIncomeBar = rodIndex == 0 && showIncome;
            final value = isIncomeBar ? d['income'] : d['expense'];
            final label = isIncomeBar ? '+' : '-';
            return BarTooltipItem(
              formatAggregate(
                ConvertedTotal(value as double, converted: converted),
                profileCurrency: currency,
                prefix: label,
              ),
              TextStyle(
                color: colorScheme.onInverseSurface,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            );
          },
        ),
      ),
      titlesData: FlTitlesData(
        show: true,
        topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        leftTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 42,
            getTitlesWidget: (value, meta) {
              if (value == 0) return const SizedBox.shrink();
              if (value == meta.max) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.only(right: AppSpacing.xs),
                child: Text(
                  formatChartAmount(value),
                  style: TextStyle(fontSize: 10, color: colorScheme.onSurfaceVariant),
                ),
              );
            },
          ),
        ),
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 28,
            getTitlesWidget: (value, meta) {
              final index = value.toInt();
              if (index < 0 || index >= data.length) return const SizedBox.shrink();
              // Show fewer labels if too many data points
              if (data.length > 7 && index % 2 != 0 && index != data.length - 1) {
                return const SizedBox.shrink();
              }
              return Padding(
                padding: const EdgeInsets.only(top: AppSpacing.sm),
                child: Text(
                  data[index]['label'] as String,
                  style: TextStyle(fontSize: 9, color: colorScheme.onSurfaceVariant),
                ),
              );
            },
          ),
        ),
      ),
      gridData: FlGridData(
        show: true,
        drawVerticalLine: false,
        horizontalInterval: maxY / 4,
        getDrawingHorizontalLine: (value) => FlLine(
          color: colorScheme.outlineVariant,
          strokeWidth: 1,
        ),
      ),
      borderData: FlBorderData(show: false),
      barGroups: List.generate(data.length, (i) {
        final d = data[i];
        final rods = <BarChartRodData>[];
        if (showIncome) {
          rods.add(BarChartRodData(
            toY: d['income'] as double,
            color: colorScheme.income,
            width: barWidth,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
          ));
        }
        if (showExpense) {
          rods.add(BarChartRodData(
            toY: d['expense'] as double,
            color: colorScheme.expense,
            width: barWidth,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
          ));
        }
        return BarChartGroupData(x: i, barRods: rods, barsSpace: 3);
      }),
    ),
    duration: const Duration(milliseconds: 300),
    curve: Curves.easeInOut,
  );
}
