import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monitrack/l10n/app_localizations.dart';
import 'package:monitrack/services/notifications/notification_texts.dart';
import 'package:monitrack/utils/formatters.dart';
import 'package:monitrack/widgets/amount_text.dart';

/// Le franc CFA d'Afrique centrale se lit « FCFA » en français et « XAF » en
/// anglais, partout où un montant est montré.
void main() {
  tearDown(() => NotificationTexts.setLocale(const Locale('fr')));

  test('le nom affiché suit la langue, les autres devises ne bougent pas', () {
    for (final code in ['XAF', 'CFA']) {
      expect(MoneyFormatter.display(code, languageCode: 'fr'), 'FCFA');
      expect(MoneyFormatter.display(code, languageCode: 'en'), 'XAF');
    }
    for (final code in ['XOF', 'EUR', '€', 'GNF']) {
      expect(MoneyFormatter.display(code, languageCode: 'fr'), code);
      expect(MoneyFormatter.display(code, languageCode: 'en'), code);
    }
  });

  test('les montants en texte suivent le changement de langue', () {
    String montant() => MoneyFormatter.format(12500,
        rowCurrency: 'XAF', profileCurrency: 'CFA', decimalPlaces: null);

    NotificationTexts.setLocale(const Locale('fr'));
    expect(montant(), '12 500 FCFA');
    NotificationTexts.setLocale(const Locale('en'));
    expect(montant(), '12 500 XAF');
  });

  test('le code servant aux calculs reste le code ISO', () {
    NotificationTexts.setLocale(const Locale('fr'));
    expect(MoneyFormatter.label('CFA', 'EUR'), 'XAF');
    expect(MoneyFormatter.isForeign('XAF', 'CFA'), isFalse);
  });

  for (final (langue, attendu) in [('fr', '1 500 FCFA'), ('en', '1 500 XAF')]) {
    testWidgets('AmountText en $langue', (tester) async {
      await tester.pumpWidget(MaterialApp(
        locale: Locale(langue),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const AmountText(1500, currency: 'XAF'),
      ));
      await tester.pumpAndSettle();
      expect(find.text(attendu, findRichText: true), findsOneWidget);
    });
  }
}
