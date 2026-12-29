import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monitrack/utils/app_theme.dart';

/// Contrastes WCAG 2.1 AA des couples texte/fond du thème
/// (docs/plan-refonte-visuelle.md, phase 6).
///
/// Seuils : 4,5:1 pour le texte courant, 3:1 pour le grand texte et les
/// éléments d'interface (bordure de champ, icône d'action, piste
/// d'interrupteur). Chaque couple est vérifié en clair et en sombre, pour la
/// couleur de marque par défaut et pour chacune des couleurs proposées dans
/// Profil > Apparence.
void main() {
  const seeds = <String, Color>{
    'marque #07929C': Color(0xFF07929C),
    'deepOrange': Colors.deepOrange,
    'blue': Colors.blue,
    'green': Colors.green,
    'purple': Colors.purple,
    'red': Colors.red,
    'teal': Colors.teal,
    'indigo': Colors.indigo,
    'pink': Colors.pink,
  };

  for (final brightness in Brightness.values) {
    final mode = brightness == Brightness.light ? 'clair' : 'sombre';
    for (final seed in seeds.entries) {
      testWidgets('thème $mode, accent ${seed.key} : contrastes AA', (
        tester,
      ) async {
        final theme = brightness == Brightness.light
            ? AppTheme.light(seed.value)
            : AppTheme.dark(seed.value);
        final failures = [
          for (final pair in themePairs(theme))
            if (pair.ratio < pair.minimum) pair.toString(),
        ];
        expect(failures, isEmpty, reason: failures.join('\n'));
      });
    }
  }

  testWidgets(
    'l\'écran d\'attente HTML reprend l\'accent et les fonds du thème',
    (tester) async {
      // web/index.html recopie ces couleurs à la main : une retouche du thème
      // doit y être reportée, sinon l'écran saute au passage de relais.
      final html = File('web/index.html').readAsStringSync();
      String hex(Color c) =>
          '#${c.toARGB32().toRadixString(16).substring(2).toUpperCase()}';
      String variable(String block, String name) => RegExp(
        '$name:\\s*(#[0-9A-Fa-f]{6})',
      ).firstMatch(block)!.group(1)!.toUpperCase();
      final lightBlock = html.substring(html.indexOf(':root {'));
      final darkBlock = html.substring(
        html.indexOf(':root[data-theme="dark"]'),
      );
      const seed = Color(0xFF07929C);
      final light = AppTheme.light(seed);
      final dark = AppTheme.dark(seed);

      expect(
        variable(lightBlock, '--fimus-accent'),
        hex(light.colorScheme.primary),
      );
      expect(
        variable(lightBlock, '--fimus-page'),
        hex(light.scaffoldBackgroundColor),
      );
      expect(
        variable(darkBlock, '--fimus-accent'),
        hex(dark.colorScheme.primary),
      );
      expect(
        variable(darkBlock, '--fimus-page'),
        hex(dark.scaffoldBackgroundColor),
      );
    },
  );

  test('le calcul de contraste suit la formule WCAG', () {
    expect(contrastRatio(Colors.black, Colors.white), closeTo(21, 0.01));
    expect(contrastRatio(Colors.white, Colors.white), closeTo(1, 0.001));
    // Valeur de référence : #767676 sur blanc = 4,54:1.
    expect(
      contrastRatio(const Color(0xFF767676), Colors.white),
      closeTo(4.54, 0.01),
    );
  });
}

/// Rapport de contraste WCAG entre deux couleurs opaques.
double contrastRatio(Color a, Color b) {
  final la = _luminance(a);
  final lb = _luminance(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

double _luminance(Color c) {
  double channel(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * channel(c.r) + 0.7152 * channel(c.g) + 0.0722 * channel(c.b);
}

class ContrastPair {
  ContrastPair(this.label, this.foreground, this.background, this.minimum);

  final String label;
  final Color foreground;
  final Color background;
  final double minimum;

  double get ratio => contrastRatio(foreground, background);

  static String _hex(Color c) =>
      '#${c.toARGB32().toRadixString(16).substring(2).toUpperCase()}';

  @override
  String toString() =>
      '$label : ${_hex(foreground)} sur ${_hex(background)} '
      '= ${ratio.toStringAsFixed(2)}:1 (minimum $minimum:1)';
}

/// Couleur de texte d'un toast coloré, comme dans `showAppToast`.
Color _toastForeground(Color background) =>
    ThemeData.estimateBrightnessForColor(background) == Brightness.dark
    ? Colors.white
    : Color.alphaBlend(Colors.black87, background);

/// Tous les couples texte/fond du thème soumis au seuil AA.
List<ContrastPair> themePairs(ThemeData theme) {
  const text = 4.5;
  const ui = 3.0;
  final s = theme.colorScheme;
  final page = theme.scaffoldBackgroundColor;

  final backgrounds = <String, Color>{'carte': s.surface, 'page': page};
  final containers = <String, Color>{
    'surfaceContainerLow': s.surfaceContainerLow,
    'surfaceContainer': s.surfaceContainer,
    'surfaceContainerHigh': s.surfaceContainerHigh,
    'surfaceContainerHighest': s.surfaceContainerHighest,
  };

  return [
    // Texte courant et texte atténué, sur tous les fonds neutres.
    for (final bg in {...backgrounds, ...containers}.entries) ...[
      ContrastPair('texte courant / ${bg.key}', s.onSurface, bg.value, text),
      ContrastPair(
        'texte atténué / ${bg.key}',
        s.onSurfaceVariant,
        bg.value,
        text,
      ),
    ],

    for (final bg in backgrounds.entries) ...[
      // Accent : liens et boutons texte.
      ContrastPair('accent / ${bg.key}', s.primary, bg.value, text),
      ContrastPair('erreur / ${bg.key}', s.error, bg.value, text),
      // Teintes sémantiques : elles colorent du texte (montants, statuts).
      ContrastPair('avertissement / ${bg.key}', s.warning, bg.value, text),
      ContrastPair('information / ${bg.key}', s.info, bg.value, text),
      ContrastPair('succès / ${bg.key}', s.success, bg.value, text),
      ContrastPair('dépense / ${bg.key}', s.expense, bg.value, text),
      ContrastPair('revenu / ${bg.key}', s.income, bg.value, text),
      // Éléments d'interface.
      ContrastPair('bordure de champ / ${bg.key}', s.outline, bg.value, ui),
    ],

    // Boutons pleins.
    ContrastPair('texte sur bouton plein', s.onPrimary, s.primary, text),
    ContrastPair('texte sur bouton destructif', s.onError, s.error, text),
    // Conteneurs teintés (puces sélectionnées, bouton flottant, bandeaux).
    ContrastPair(
      'texte sur conteneur d\'accent',
      s.onPrimaryContainer,
      s.primaryContainer,
      text,
    ),
    ContrastPair('icône du bouton flottant', s.primary, s.primaryContainer, ui),
    ContrastPair(
      'texte sur bandeau d\'avertissement',
      s.onWarningContainer,
      s.warningContainer,
      text,
    ),
    ContrastPair(
      'texte sur bandeau d\'information',
      s.onInfoContainer,
      s.infoContainer,
      text,
    ),

    // Toasts et infobulles.
    ContrastPair('toast neutre', s.onInverseSurface, s.inverseSurface, text),
    ContrastPair(
      'action du toast neutre',
      s.inversePrimary,
      s.inverseSurface,
      text,
    ),
    ContrastPair(
      'toast de succès',
      _toastForeground(s.success),
      s.success,
      text,
    ),
    ContrastPair('toast d\'erreur', _toastForeground(s.error), s.error, text),
    ContrastPair(
      'toast d\'avertissement',
      _toastForeground(s.warning),
      s.warning,
      text,
    ),

    // Interrupteur : pastille sur piste active.
    ContrastPair('interrupteur actif', s.onPrimary, s.primary, ui),
    // Interrupteur éteint : pastille blanche sur piste, piste sur carte.
    ContrastPair('pastille d\'interrupteur éteint', Colors.white, s.outline, ui),
    ContrastPair('piste d\'interrupteur éteint', s.outline, s.surface, ui),
  ];
}
