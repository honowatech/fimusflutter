import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monitrack/l10n/app_localizations.dart';
import 'package:monitrack/utils/app_theme.dart';
import 'package:monitrack/widgets/amount_text.dart';
import 'package:monitrack/widgets/app_feedback.dart';
import 'package:monitrack/widgets/app_list_row.dart';
import 'package:monitrack/widgets/app_pickers.dart';
import 'package:monitrack/widgets/empty_state.dart';
import 'package:monitrack/widgets/section_header.dart';
import 'package:monitrack/widgets/skeleton.dart';

/// Composants partagés de la refonte visuelle (phase 3).
void main() {
  Widget app(Widget child) => MaterialApp(
        locale: const Locale('fr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light(const Color(0xFF07929C)),
        home: Scaffold(body: child),
      );

  Widget bouton(Future<void> Function(BuildContext) action) => Builder(
        builder: (context) => TextButton(
          onPressed: () => action(context),
          child: const Text('ouvrir'),
        ),
      );

  group('showAppToast', () {
    testWidgets('affiche le message avec la couleur de son ton',
        (tester) async {
      await tester.pumpWidget(app(bouton((context) async {
        showAppToast(context, 'échec', kind: AppToastKind.error);
      })));
      await tester.tap(find.text('ouvrir'));
      await tester.pumpAndSettle();

      expect(find.text('échec'), findsOneWidget);
      final snackBar = tester.widget<SnackBar>(find.byType(SnackBar));
      final scheme = Theme.of(tester.element(find.text('ouvrir'))).colorScheme;
      expect(snackBar.backgroundColor, scheme.error);
    });

    testWidgets('un second message ne ferme pas le premier', (tester) async {
      await tester.pumpWidget(app(bouton((context) async {
        showAppToast(context, 'premier');
        showAppToast(context, 'second');
      })));
      await tester.tap(find.text('ouvrir'));
      await tester.pumpAndSettle();

      expect(find.text('premier'), findsOneWidget);
      expect(find.text('second'), findsNothing);
    });

    testWidgets('ne fait rien sans ScaffoldMessenger', (tester) async {
      await tester.pumpWidget(Directionality(
        textDirection: TextDirection.ltr,
        child: bouton((context) async => showAppToast(context, 'message')),
      ));
      await tester.tap(find.text('ouvrir'));
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    testWidgets('accepte une icône libre', (tester) async {
      await tester.pumpWidget(app(bouton((context) async {
        showAppToast(context, 'hors ligne', icon: Icons.cloud_off_outlined);
      })));
      await tester.tap(find.text('ouvrir'));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.cloud_off_outlined), findsOneWidget);
    });

    testWidgets('porte une action', (tester) async {
      var appels = 0;
      await tester.pumpWidget(app(bouton((context) async => showAppToast(
            context,
            'supprimé',
            actionLabel: 'Rétablir',
            onAction: () => appels++,
          ))));
      await tester.tap(find.text('ouvrir'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rétablir'));
      expect(appels, 1);
    });
  });

  group('showAppConfirm', () {
    Future<List<bool>> ouvrir(WidgetTester tester) async {
      final resultats = <bool>[];
      await tester.pumpWidget(app(bouton((context) async {
        resultats.add(await showAppConfirm(
          context,
          title: 'Supprimer ?',
          message: 'Action définitive.',
          confirmLabel: 'Supprimer',
          destructive: true,
        ));
      })));
      await tester.tap(find.text('ouvrir'));
      await tester.pumpAndSettle();
      return resultats;
    }

    testWidgets('renvoie true à la confirmation', (tester) async {
      final resultats = await ouvrir(tester);
      expect(find.text('Action définitive.'), findsOneWidget);
      await tester.tap(find.text('Supprimer'));
      await tester.pumpAndSettle();
      expect(resultats, [true]);
    });

    testWidgets('renvoie false à l\'annulation', (tester) async {
      final resultats = await ouvrir(tester);
      await tester.tap(find.text('Annuler'));
      await tester.pumpAndSettle();
      expect(resultats, [false]);
    });

    testWidgets('renvoie false si le dialogue est fermé', (tester) async {
      final resultats = await ouvrir(tester);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(resultats, [false]);
    });
  });

  group('AmountText', () {
    String texte(WidgetTester tester) =>
        tester.widget<RichText>(find.byType(RichText)).text.toPlainText();

    testWidgets('arrondit à l\'unité et affiche la devise', (tester) async {
      await tester.pumpWidget(app(const AmountText(19000, currency: 'XAF')));
      expect(texte(tester), '19 000 FCFA');
    });

    testWidgets('signe les montants', (tester) async {
      await tester.pumpWidget(app(const Column(children: [
        AmountText(500, currency: 'XAF', signed: true),
        AmountText(-500, currency: 'XAF', signed: true),
      ])));
      final textes = tester
          .widgetList<RichText>(find.byType(RichText))
          .map((t) => t.text.toPlainText())
          .toList();
      expect(textes, ['+500 FCFA', '-500 FCFA']);
    });

    testWidgets('colore selon le signe', (tester) async {
      await tester.pumpWidget(app(const AmountText(
        -500,
        currency: 'XAF',
        tone: AmountTone.bySign,
      )));
      final scheme =
          Theme.of(tester.element(find.byType(AmountText))).colorScheme;
      final texte = tester.widget<Text>(find.byType(Text));
      expect(texte.textSpan?.style?.color, scheme.expense);
    });
  });

  group('AppListRow', () {
    testWidgets('chevron quand la ligne est cliquable', (tester) async {
      var appuis = 0;
      await tester.pumpWidget(app(AppListRow(
        icon: Icons.person,
        title: 'Mes contacts',
        subtitle: 'Gérer',
        onTap: () => appuis++,
      )));
      expect(find.byIcon(Icons.chevron_right_rounded), findsOneWidget);
      await tester.tap(find.text('Mes contacts'));
      expect(appuis, 1);
    });

    testWidgets('pas de chevron sans action', (tester) async {
      await tester.pumpWidget(app(const AppListRow(title: 'Pseudo')));
      expect(find.byIcon(Icons.chevron_right_rounded), findsNothing);
    });
  });

  testWidgets('AppListRow accepte des marges et un pied libres',
      (tester) async {
    await tester.pumpWidget(app(const AppListRow(
      title: 'Loyer',
      padding: EdgeInsets.zero,
      footer: Text('pied'),
    )));
    expect(find.text('pied'), findsOneWidget);
    expect(tester.getTopLeft(find.text('Loyer')).dx, 0);
  });

  testWidgets('EmptyState compact réduit le médaillon', (tester) async {
    await tester.pumpWidget(app(const EmptyState(
      title: 'Aucune opération',
      compact: true,
    )));
    final icone = tester.widget<Icon>(find.byType(Icon));
    expect(icone.size, 24);
  });

  testWidgets('AppListRow : titre sur deux lignes, badge et état désactivé',
      (tester) async {
    var appuis = 0;
    await tester.pumpWidget(app(AppListRow(
      title: 'Inclure les frais de retrait',
      titleMaxLines: 2,
      subtitle: 'Description longue',
      subtitleMaxLines: null,
      titleTrailing: const Text('masqué'),
      enabled: false,
      onTap: () => appuis++,
    )));
    expect(find.text('masqué'), findsOneWidget);
    final titre = tester.widget<Text>(find.text('Inclure les frais de retrait'));
    expect(titre.maxLines, 2);
    expect(tester.widget<Text>(find.text('Description longue')).maxLines,
        isNull);
    await tester.tap(find.text('Inclure les frais de retrait'));
    expect(appuis, 0);
    expect(find.byIcon(Icons.chevron_right_rounded), findsNothing);
  });

  testWidgets('AmountText : petite taille et couleur imposée', (tester) async {
    const teinte = Color(0xFFF57C00);
    await tester.pumpWidget(app(const AmountText(
      250,
      currency: 'XAF',
      size: AmountSize.small,
      color: teinte,
    )));
    final texte = tester.widget<Text>(find.byType(Text));
    expect(texte.textSpan?.style?.color, teinte);
    final theme = Theme.of(tester.element(find.byType(AmountText)));
    expect(texte.textSpan?.style?.fontSize,
        theme.textTheme.bodyMedium?.fontSize);
  });

  testWidgets('AmountText : montant converti et devise étrangère',
      (tester) async {
    await tester.pumpWidget(app(const AmountText(
      1250,
      currency: 'EUR',
      approximate: true,
      italic: true,
    )));
    expect(find.text('≈ 1 250 EUR', findRichText: true), findsOneWidget);
    final texte = tester.widget<Text>(find.byType(Text));
    expect(texte.textSpan?.style?.fontStyle, FontStyle.italic);
  });

  testWidgets('EmptyState : icône sur le bouton d\'action', (tester) async {
    var appuis = 0;
    await tester.pumpWidget(app(EmptyState(
      title: 'Aucun opérateur',
      actionLabel: 'Ajouter un opérateur',
      actionIcon: Icons.add_rounded,
      onAction: () => appuis++,
    )));
    expect(find.byIcon(Icons.add_rounded), findsOneWidget);
    await tester.tap(find.text('Ajouter un opérateur'));
    expect(appuis, 1);
  });

  testWidgets('SectionHeader déclenche son action', (tester) async {
    var appuis = 0;
    await tester.pumpWidget(app(SectionHeader(
      'Annonces',
      actionLabel: 'Tout voir',
      onAction: () => appuis++,
    )));
    await tester.tap(find.text('Tout voir'));
    expect(appuis, 1);
  });

  testWidgets('EmptyState affiche titre, message et action', (tester) async {
    var appuis = 0;
    await tester.pumpWidget(app(EmptyState(
      title: 'Aucun produit',
      message: 'Ajoutez votre premier produit.',
      actionLabel: 'Ajouter',
      onAction: () => appuis++,
    )));
    expect(find.text('Ajoutez votre premier produit.'), findsOneWidget);
    await tester.tap(find.text('Ajouter'));
    expect(appuis, 1);
  });

  testWidgets('SkeletonList se construit et se libère', (tester) async {
    await tester.pumpWidget(app(const SkeletonList(count: 3)));
    expect(find.byType(Skeleton), findsNWidgets(12));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpWidget(app(const SizedBox()));
    expect(tester.takeException(), isNull);
  });

  group('sélecteurs en feuille du bas', () {
    testWidgets('showAppSelect renvoie la valeur choisie', (tester) async {
      final resultats = <String?>[];
      await tester.pumpWidget(app(bouton((context) async {
        resultats.add(await showAppSelect<String>(
          context,
          title: 'Devise',
          selected: 'XAF',
          options: const [
            AppSelectOption(value: 'XAF', label: 'Franc CFA'),
            AppSelectOption(value: 'EUR', label: 'Euro'),
          ],
        ));
      })));
      await tester.tap(find.text('ouvrir'));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
      await tester.tap(find.text('Euro'));
      await tester.pumpAndSettle();
      expect(resultats, ['EUR']);
    });

    testWidgets('showAppSelectOption distingue une option nulle d\'une fermeture',
        (tester) async {
      final resultats = <AppSelectOption<String?>?>[];
      await tester.pumpWidget(app(bouton((context) async {
        resultats.add(await showAppSelectOption<String?>(
          context,
          title: 'Compte',
          options: const [
            AppSelectOption(value: null, label: 'Aucun compte'),
            AppSelectOption(value: 'a', label: 'Caisse'),
          ],
        ));
      })));
      await tester.tap(find.text('ouvrir'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Aucun compte'));
      await tester.pumpAndSettle();
      expect(resultats.single, isNotNull);
      expect(resultats.single!.value, isNull);
    });

    testWidgets('AppSelectField affiche la valeur, ouvre la feuille et valide',
        (tester) async {
      final cle = GlobalKey<FormState>();
      String? valeur;
      final choix = <String?>[];
      await tester.pumpWidget(app(StatefulBuilder(
        builder: (context, setState) => Form(
          key: cle,
          child: AppSelectField<String>(
            value: valeur,
            decoration: const InputDecoration(labelText: 'Fréquence'),
            options: const [
              AppSelectOption(value: 'm', label: 'Mensuelle'),
              AppSelectOption(value: 'h', label: 'Hebdomadaire'),
            ],
            validator: (v) => v == null ? 'Obligatoire' : null,
            onChanged: (v) => setState(() {
              valeur = v;
              choix.add(v);
            }),
          ),
        ),
      )));

      expect(cle.currentState!.validate(), isFalse);
      await tester.pump();
      expect(find.text('Obligatoire'), findsOneWidget);

      await tester.tap(find.byType(AppSelectField<String>));
      await tester.pumpAndSettle();
      // Le libellé du champ sert de titre à la feuille.
      expect(find.text('Fréquence'), findsNWidgets(2));
      await tester.tap(find.text('Hebdomadaire'));
      await tester.pumpAndSettle();

      expect(choix, ['h']);
      expect(find.text('Hebdomadaire'), findsOneWidget);
      expect(cle.currentState!.validate(), isTrue);
    });

    testWidgets('AppSelectField tolère une valeur absente des options',
        (tester) async {
      await tester.pumpWidget(app(AppSelectField<String>(
        value: 'orpheline',
        decoration: const InputDecoration(labelText: 'Contact'),
        options: const [AppSelectOption(value: 'a', label: 'Awa')],
        onChanged: (_) {},
      )));
      expect(tester.takeException(), isNull);
      expect(find.text('Awa'), findsNothing);
    });

    testWidgets('AppSelectPill affiche l\'option courante et notifie le choix',
        (tester) async {
      final choix = <String>[];
      await tester.pumpWidget(app(AppSelectPill<String>(
        value: 'all',
        title: 'Type',
        options: const [
          AppSelectOption(value: 'all', label: 'Tous'),
          AppSelectOption(value: 'income', label: 'Revenus'),
        ],
        onChanged: choix.add,
      )));
      expect(find.text('Tous'), findsOneWidget);
      await tester.tap(find.byType(AppSelectPill<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Revenus'));
      await tester.pumpAndSettle();
      expect(choix, ['income']);
    });

    testWidgets('showAppDatePicker renvoie la date validée', (tester) async {
      final resultats = <DateTime?>[];
      await tester.pumpWidget(app(bouton((context) async {
        resultats.add(await showAppDatePicker(
          context,
          initialDate: DateTime(2026, 12, 10),
          firstDate: DateTime(2026, 1, 1),
          lastDate: DateTime(2026, 12, 31),
        ));
      })));
      await tester.tap(find.text('ouvrir'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('15'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Valider'));
      await tester.pumpAndSettle();
      expect(resultats, [DateTime(2026, 12, 15)]);
    });

    testWidgets('showAppDatePicker renvoie null à l\'annulation',
        (tester) async {
      final resultats = <DateTime?>[];
      await tester.pumpWidget(app(bouton((context) async {
        resultats.add(await showAppDatePicker(
          context,
          initialDate: DateTime(2026, 12, 10),
          firstDate: DateTime(2026, 1, 1),
          lastDate: DateTime(2026, 12, 31),
        ));
      })));
      await tester.tap(find.text('ouvrir'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Annuler'));
      await tester.pumpAndSettle();
      expect(resultats, [null]);
    });
  });
}
