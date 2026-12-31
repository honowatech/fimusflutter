import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../utils/app_theme.dart';
import 'currency_display.dart';
import 'expense_chart_data.dart';

/// Courbes revenus / dépenses du tableau de bord.
///
/// Comme pour l'histogramme, [data] est déjà exprimé en [currency] et
/// [converted] indique si ces points résultent d'une conversion.
Widget buildExpenseLineChart(
    List<Map<String, dynamic>> data, bool showIncome, bool showExpense, String currency,
    ColorScheme colorScheme, {bool converted = false}) {
  double maxY = 0;
  for (final d in data) {
    if (showIncome) maxY = max(maxY, (d['income'] as double));
    if (showExpense) maxY = max(maxY, (d['expense'] as double));
  }
  if (maxY == 0) maxY = 100;
  maxY = maxY * 1.2;

  final lineBarsData = <LineChartBarData>[];

  if (showIncome) {
    lineBarsData.add(LineChartBarData(
      spots: List.generate(data.length, (i) => FlSpot(i.toDouble(), data[i]['income'] as double)),
      isCurved: true,
      curveSmoothness: 0.3,
      // Sans cela, la courbe plonge sous zéro entre deux points.
      preventCurveOverShooting: true,
      color: colorScheme.income,
      barWidth: 2.5,
      isStrokeCapRound: true,
      dotData: FlDotData(
        show: data.length <= 14,
        getDotPainter: (spot, percent, bar, index) => FlDotCirclePainter(
          radius: 3,
          color: colorScheme.surface,
          strokeWidth: 2,
          strokeColor: colorScheme.income,
        ),
      ),
      belowBarData: BarAreaData(
        show: true,
        color: colorScheme.income.withValues(alpha: 0.12),
      ),
    ));
  }

  if (showExpense) {
    lineBarsData.add(LineChartBarData(
      spots: List.generate(data.length, (i) => FlSpot(i.toDouble(), data[i]['expense'] as double)),
      isCurved: true,
      curveSmoothness: 0.3,
      // Sans cela, la courbe plonge sous zéro entre deux points.
      preventCurveOverShooting: true,
      color: colorScheme.expense,
      barWidth: 2.5,
      isStrokeCapRound: true,
      dotData: FlDotData(
        show: data.length <= 14,
        getDotPainter: (spot, percent, bar, index) => FlDotCirclePainter(
          radius: 3,
          color: colorScheme.surface,
          strokeWidth: 2,
          strokeColor: colorScheme.expense,
        ),
      ),
      belowBarData: BarAreaData(
        show: true,
        color: colorScheme.expense.withValues(alpha: 0.12),
      ),
    ));
  }

  return LineChart(
    LineChartData(
      maxY: maxY,
      minY: 0,
      lineTouchData: LineTouchData(
        enabled: true,
        touchTooltipData: LineTouchTooltipData(
          // Infobulle en surface inversée (sombre en clair, claire en
          // sombre) avec son texte assorti : le signe `+`/`-` distingue
          // revenus et dépenses, sans couleur qui suppose un fond donné.
          getTooltipColor: (_) => colorScheme.inverseSurface,
          tooltipPadding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.xs,
          ),
          tooltipMargin: AppSpacing.sm,
          getTooltipItems: (touchedSpots) {
            return touchedSpots.map((spot) {
              final isIncome = spot.barIndex == 0 && showIncome;
              final label = isIncome ? '+' : '-';
              return LineTooltipItem(
                formatAggregate(
                  ConvertedTotal(spot.y, converted: converted),
                  profileCurrency: currency,
                  prefix: label,
                ),
                TextStyle(
                  color: colorScheme.onInverseSurface,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              );
            }).toList();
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
            interval: 1,
            getTitlesWidget: (value, meta) {
              final index = value.toInt();
              if (index < 0 || index >= data.length) return const SizedBox.shrink();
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
      lineBarsData: lineBarsData,
    ),
    duration: const Duration(milliseconds: 300),
    curve: Curves.easeInOut,
  );
}
