import 'package:flutter/material.dart';
import 'package:monitrack/l10n/app_localizations.dart';
import 'package:provider/provider.dart';
import '../providers/expense_provider.dart';
import '../providers/profile_provider.dart';
// Outils d'affichage multi-devise mutualisés avec les onglets « Dépenses » :
// le bandeau affiche les mêmes agrégats que le tableau de bord, il doit les
// calculer de la même façon.
import '../screens/expense/currency_display.dart';
import '../utils/app_theme.dart';
import '../utils/formatters.dart';
import 'amount_text.dart';
import 'app_icons.dart';
import 'section_header.dart';

/// Bandeau récapitulatif : dépenses et entrées sur les 7 derniers jours.
class WeeklySummaryBand extends StatelessWidget {
  const WeeklySummaryBand({super.key});

  @override
  Widget build(BuildContext context) => ExchangeRatesBuilder(
        // Taux récupérés une seule fois pour le bandeau : les deux totaux sont
        // des agrégats, ils mêlent les devises des opérations de la semaine.
        builder: _buildBand,
      );

  Widget _buildBand(BuildContext context, Map<String, double> rates) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day).subtract(const Duration(days: 6));

    final expenseProvider = context.watch<ExpenseProvider>();
    final currency = context.watch<ProfileProvider>().profile.currency;

    // `getTotalExpenses` / `getTotalIncomes` additionnent des montants bruts :
    // sur un historique multi-devise, le résultat n'est pas un total mal
    // libellé mais un total faux. On convertit donc ligne par ligne avant de
    // sommer, sur le même périmètre d'opérations que ces deux méthodes.
    final expenses = sumConverted(
      expenseProvider.getFilteredExpenses(start, now, type: 'expense'),
      profileCurrency: currency,
      activeRates: rates,
    );
    final incomes = sumConverted(
      expenseProvider.getFilteredExpenses(start, now, type: 'income'),
      profileCurrency: currency,
      activeRates: rates,
    );

    final mutedStyle = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          l10n.last7Days,
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
        ),
        // Carte du thème : fond uni, filet `outlineVariant`, aucune ombre.
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Solde net de la période, en grand : entrées moins dépenses,
                // sur les deux totaux déjà convertis ci-dessus.
                Text(l10n.netBalance, style: mutedStyle),
                const SizedBox(height: AppSpacing.xs),
                _AggregateAmount(
                  amount: incomes.amount - expenses.amount,
                  converted: incomes.converted || expenses.converted,
                  currency: currency,
                  tone: AmountTone.bySign,
                  size: AmountSize.large,
                ),
                const SizedBox(height: AppSpacing.lg),
                const Divider(height: 1),
                const SizedBox(height: AppSpacing.lg),
                IntrinsicHeight(
                  child: Row(
                    children: [
                      Expanded(
                        child: _SummaryItem(
                          label: l10n.expenses,
                          icon: AppIcons.arrowUp,
                          color: theme.colorScheme.expense,
                          tone: AmountTone.expense,
                          total: expenses,
                          currency: currency,
                        ),
                      ),
                      const VerticalDivider(width: AppSpacing.xl),
                      Expanded(
                        child: _SummaryItem(
                          label: l10n.incomeEntries,
                          icon: AppIcons.arrowDown,
                          color: theme.colorScheme.income,
                          tone: AmountTone.income,
                          total: incomes,
                          currency: currency,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _SummaryItem extends StatelessWidget {
  const _SummaryItem({
    required this.label,
    required this.icon,
    required this.color,
    required this.tone,
    required this.total,
    required this.currency,
  });

  final String label;
  final IconData icon;
  final Color color;
  final AmountTone tone;

  /// Total de la période, déjà ramené à la devise du profil.
  final ConvertedTotal total;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Icon(icon, color: color, size: 16),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        _AggregateAmount(
          amount: total.amount,
          converted: total.converted,
          currency: currency,
          tone: tone,
        ),
      ],
    );
  }
}

/// Montant d'un agrégat : [AmountText] précédé de « ≈ » quand le total est
/// issu d'une conversion (aucune clé de traduction ne le dit en mots).
class _AggregateAmount extends StatelessWidget {
  const _AggregateAmount({
    required this.amount,
    required this.converted,
    required this.currency,
    required this.tone,
    this.size = AmountSize.regular,
  });

  final double amount;
  final bool converted;
  final String currency;
  final AmountTone tone;
  final AmountSize size;

  @override
  Widget build(BuildContext context) {
    return AmountText(
      amount,
      // Devise du profil, normalisée comme partout ailleurs (`CFA` → `XAF`) :
      // le total y a été converti.
      currency: MoneyFormatter.label(null, currency),
      tone: tone,
      size: size,
      approximate: converted,
    );
  }
}
