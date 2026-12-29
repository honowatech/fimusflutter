import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monitrack/l10n/app_localizations.dart';
import 'package:monitrack/utils/app_theme.dart';
import 'package:monitrack/widgets/app_list_row.dart';
import 'package:monitrack/widgets/empty_state.dart';
import 'package:monitrack/widgets/searchable_country_dropdown.dart';
import 'package:monitrack/widgets/section_header.dart';
import 'package:monitrack/widgets/settings_section_card.dart';

/// Groupes de réglages du profil (refonte visuelle, phase 4).
void main() {
  Widget app(Widget child, {bool dark = false}) => MaterialApp(
        locale: const Locale('fr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: dark
            ? AppTheme.dark(const Color(0xFF07929C))
            : AppTheme.light(const Color(0xFF07929C)),
        home: Scaffold(body: SingleChildScrollView(child: child)),
      );

  group('SettingsSectionCard', () {
    testWidgets('pose le titre et son action au-dessus de la carte',
        (tester) async {
      await tester.pumpWidget(app(SettingsSectionCard(
        title: 'Sécurité',
        action: TextButton(onPressed: () {}, child: const Text('Ajouter')),
        children: const [
          AppListRow(title: 'Première'),
          Divider(height: 1),
          AppListRow(title: 'Seconde'),
        ],
      )));

      expect(find.byType(SectionHeader), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(SectionHeader),
          matching: find.text('Ajouter'),
        ),
        findsOneWidget,
      );
      // Le titre est hors de la carte, les lignes dedans.
      expect(
        find.descendant(of: find.byType(Card), matching: find.text('Sécurité')),
        findsNothing,
      );
      expect(
        find.descendant(of: find.byType(Card), matching: find.text('Seconde')),
        findsOneWidget,
      );
      expect(
        tester.getTopLeft(find.text('Sécurité')).dy,
        lessThan(tester.getTopLeft(find.byType(Card)).dy),
      );
    });

    testWidgets('sans titre, n\'affiche que la carte', (tester) async {
      await tester.pumpWidget(app(const SettingsSectionCard(
        children: [AppListRow(title: 'Seule')],
      )));

      expect(find.byType(SectionHeader), findsNothing);
      expect(find.text('Seule'), findsOneWidget);
    });
  });

  group('SettingsRow', () {
    testWidgets('la ligne à interrupteur bascule par l\'interrupteur ou par '
        'un appui sur la ligne', (tester) async {
      var value = false;
      await tester.pumpWidget(app(StatefulBuilder(
        builder: (context, setState) => SettingsSectionCard(
          children: [
            SettingsRow.toggle(
              title: 'Heures calmes',
              description: 'Suspendre les notifications.',
              value: value,
              onChanged: (next) => setState(() => value = next),
            ),
          ],
        ),
      )));

      await tester.tap(find.text('Heures calmes'));
      await tester.pump();
      expect(value, isTrue);

      await tester.tap(find.byType(Switch));
      await tester.pump();
      expect(value, isFalse);
    });

    testWidgets('onChanged nul neutralise la ligne à interrupteur',
        (tester) async {
      await tester.pumpWidget(app(SettingsRow.toggle(
        title: 'Heures calmes',
        value: true,
        onChanged: null,
      )));

      expect(tester.widget<Switch>(find.byType(Switch)).onChanged, isNull);
      expect(find.byType(InkWell), findsNothing);
    });

    testWidgets('une ligne désactivée ne réagit plus à l\'appui',
        (tester) async {
      var taps = 0;
      await tester.pumpWidget(app(SettingsRow(
        title: 'Budgets mensuels par catégorie',
        description: 'Aucun suivi configuré',
        enabled: false,
        onTap: () => taps++,
      )));

      await tester.tap(find.text('Budgets mensuels par catégorie'));
      expect(taps, 0);
    });

    testWidgets('affiche la description en entier, en clair comme en sombre',
        (tester) async {
      const description =
          'Nécessaires pour déclencher les rappels à l\'heure précise. Sans '
          'elles, Android peut les retarder de plusieurs heures.';
      for (final dark in [false, true]) {
        await tester.pumpWidget(app(
          const SettingsRow(title: 'Non autorisées', description: description),
          dark: dark,
        ));

        final text = tester.widget<Text>(find.text(description));
        expect(text.maxLines, isNull);
        expect(tester.takeException(), isNull);
      }
    });
  });

  group('SearchableCountryDropdown', () {
    const countries = <Map<String, dynamic>>[
      {'name': 'Cameroun', 'code': 'CM', 'flag': '🇨🇲'},
      {'name': 'Gabon', 'code': 'GA', 'flag': '🇬🇦'},
    ];

    Widget dropdown(ValueChanged<String?> onChanged) =>
        SearchableCountryDropdown<String>(
          countries: countries,
          labelBuilder: (c) => c['name'] as String,
          valueBuilder: (c) => c['name'] as String,
          hint: 'Tous les pays',
          onChanged: onChanged,
        );

    testWidgets('choisir un pays dans le dialogue le renvoie et l\'affiche',
        (tester) async {
      String? picked;
      await tester.pumpWidget(app(dropdown((value) => picked = value)));

      await tester.tap(find.text('Tous les pays'));
      await tester.pumpAndSettle();
      expect(find.byType(AppListRow), findsNWidgets(2));

      await tester.tap(find.text('Gabon'));
      await tester.pumpAndSettle();

      expect(picked, 'Gabon');
      expect(find.byType(Dialog), findsNothing);
      expect(find.text('Gabon'), findsOneWidget);
    });

    testWidgets('une recherche sans résultat affiche l\'état vide',
        (tester) async {
      await tester.pumpWidget(app(dropdown((_) {})));

      await tester.tap(find.text('Tous les pays'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'zzz');
      await tester.pumpAndSettle();

      final l10n =
          AppLocalizations.of(tester.element(find.byType(EmptyState)))!;
      expect(find.byType(AppListRow), findsNothing);
      expect(find.text(l10n.noCountryFound), findsOneWidget);
    });
  });
}
