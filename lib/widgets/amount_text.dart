import 'package:flutter/material.dart';

import '../utils/app_theme.dart';
import '../utils/formatters.dart';

/// Ton d'un montant : neutre, revenu, dépense, ou déduit du signe.
enum AmountTone { neutral, income, expense, bySign }

/// Taille d'un montant.
enum AmountSize { regular, large }

/// Montant suivi de sa devise, avec chiffres à chasse fixe pour que les
/// colonnes de nombres s'alignent.
///
/// La devise est affichée plus petite et atténuée. [tone] donne la couleur :
/// revenu (vert), dépense (rouge), ou [AmountTone.bySign] pour la déduire du
/// signe de [amount]. [signed] préfixe d'un `+` les montants positifs ; les
/// montants négatifs portent toujours leur `-`.
class AmountText extends StatelessWidget {
  final num amount;

  /// Libellé de devise déjà résolu (voir `MoneyFormatter.label`).
  final String currency;
  final AmountTone tone;
  final AmountSize size;
  final bool signed;

  /// `null` arrondit à l'unité ; sinon nombre de décimales.
  final int? decimalPlaces;
  final TextAlign? textAlign;

  const AmountText(
    this.amount, {
    super.key,
    required this.currency,
    this.tone = AmountTone.neutral,
    this.size = AmountSize.regular,
    this.signed = false,
    this.decimalPlaces,
    this.textAlign,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final base = size == AmountSize.large
        ? theme.textTheme.amountLarge
        : theme.textTheme.amount;

    final color = switch (tone) {
      AmountTone.neutral => scheme.onSurface,
      AmountTone.income => scheme.income,
      AmountTone.expense => scheme.expense,
      AmountTone.bySign => amount > 0
          ? scheme.income
          : (amount < 0 ? scheme.expense : scheme.onSurface),
    };

    final body = decimalPlaces == null
        ? amount.abs().round().formatAmount()
        : amount.abs().formatAmountDouble(decimalPlaces: decimalPlaces!);
    final sign = amount < 0 ? '-' : (signed && amount > 0 ? '+' : '');

    return Text.rich(
      TextSpan(
        style: base?.copyWith(color: color),
        children: [
          TextSpan(text: '$sign$body'),
          TextSpan(
            text: ' $currency',
            style: TextStyle(
              fontSize: (base?.fontSize ?? 16) * 0.7,
              fontWeight: FontWeight.w500,
              letterSpacing: 0,
              color: tone == AmountTone.neutral
                  ? scheme.onSurfaceVariant
                  : color.withValues(alpha: 0.85),
            ),
          ),
        ],
      ),
      textAlign: textAlign,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}
