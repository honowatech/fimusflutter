import 'package:flutter/material.dart';

import '../utils/app_theme.dart';
import '../utils/formatters.dart';
import 'app_selectable.dart';

/// Ton d'un montant : neutre, revenu, dépense, ou déduit du signe.
enum AmountTone { neutral, income, expense, bySign }

/// Taille d'un montant.
enum AmountSize { small, regular, large }

/// Montant suivi de sa devise, avec chiffres à chasse fixe pour que les
/// colonnes de nombres s'alignent.
///
/// La devise est affichée plus petite et atténuée. [tone] donne la couleur :
/// revenu (vert), dépense (rouge), ou [AmountTone.bySign] pour la déduire du
/// signe de [amount]. [signed] préfixe d'un `+` les montants positifs ; les
/// montants négatifs portent toujours leur `-`.
class AmountText extends StatelessWidget {
  final num amount;

  /// Code de devise déjà résolu (voir `MoneyFormatter.label`) ; son nom affiché
  /// dépend de la langue.
  final String currency;
  final AmountTone tone;
  final AmountSize size;
  final bool signed;

  /// `null` arrondit à l'unité ; sinon nombre de décimales.
  final int? decimalPlaces;
  final TextAlign? textAlign;

  /// Couleur imposée (teinte d'un opérateur, d'une catégorie…) ; prend le pas
  /// sur [tone].
  final Color? color;

  /// Préfixe d'un « ≈ » : le montant résulte d'une conversion de devise.
  final bool approximate;

  /// Italique : le montant est libellé dans une devise autre que celle du
  /// profil.
  final bool italic;

  /// Sélection du montant à la souris (web). `null` : automatique, c'est-à-dire
  /// sélectionnable sauf dans un élément cliquable, où la sélection prendrait
  /// le clic destiné à la ligne ou au bouton.
  final bool? selectable;

  const AmountText(
    this.amount, {
    super.key,
    required this.currency,
    this.tone = AmountTone.neutral,
    this.size = AmountSize.regular,
    this.signed = false,
    this.decimalPlaces,
    this.textAlign,
    this.color,
    this.approximate = false,
    this.italic = false,
    this.selectable,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final base = switch (size) {
      AmountSize.large => theme.textTheme.amountLarge,
      AmountSize.regular => theme.textTheme.amount,
      AmountSize.small => theme.textTheme.bodyMedium?.copyWith(
          fontWeight: FontWeight.w500,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
    };

    final color = this.color ?? switch (tone) {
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

    final currencyName = MoneyFormatter.display(
      currency,
      languageCode: Localizations.maybeLocaleOf(context)?.languageCode,
    );

    final text = Text.rich(
      TextSpan(
        style: base?.copyWith(
          color: color,
          fontStyle: italic ? FontStyle.italic : null,
        ),
        children: [
          if (approximate)
            TextSpan(
              text: '≈ ',
              style: TextStyle(
                color: this.color == null && tone == AmountTone.neutral
                    ? scheme.onSurfaceVariant
                    : color.withValues(alpha: 0.85),
              ),
            ),
          TextSpan(text: '$sign$body'),
          TextSpan(
            text: ' $currencyName',
            style: TextStyle(
              fontSize: (base?.fontSize ?? 16) * 0.7,
              fontWeight: FontWeight.w500,
              letterSpacing: 0,
              color: this.color == null && tone == AmountTone.neutral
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

    final canSelect = AppSelectable.active &&
        (selectable ?? !AppSelectable.isInsideTappable(context));
    return canSelect ? AppSelectable(enabled: true, child: text) : text;
  }
}
