import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monitrack/l10n/app_localizations.dart';
import 'package:monitrack/models/contact.dart';
import 'package:monitrack/providers/contact_provider.dart';
import 'package:monitrack/providers/profile_provider.dart';
import 'package:monitrack/screens/profile/dialogs/profile_identity_dialog.dart';
import 'package:monitrack/screens/login_screen.dart';
import 'package:monitrack/utils/app_theme.dart';
import 'package:monitrack/widgets/add_contact_bottom_sheet.dart';
import 'package:monitrack/widgets/amount_text.dart';
import 'package:monitrack/widgets/app_list_row.dart';
import 'package:monitrack/widgets/app_loading_screen.dart';
import 'package:monitrack/widgets/app_selectable.dart';
import 'package:monitrack/widgets/app_tappable.dart';
import 'package:monitrack/widgets/keyboard_focus_ring.dart';
import 'package:monitrack/widgets/submit_on_enter.dart';
import 'package:monitrack/widgets/web_app_frame.dart';
import 'package:provider/provider.dart';

class _Contacts extends ContactProvider {
  int appels = 0;

  @override
  Future<Contact> addContact(String code, {String? alias}) async {
    appels++;
    return Contact(id: 1, name: 'Awa', email: '', userCode: code);
  }
}

/// Spécificités navigateur (phase 5 de la refonte visuelle) : anneau de focus,
/// Entrée pour valider, texte sélectionnable, cadre grand écran, infobulles.
///
/// Les tests tournent hors navigateur : les comportements réservés au web y
/// sont activés par leur paramètre (`enabled`, `AppSelectable.debugOverride`).
void main() {
  Widget app(Widget child, {String langue = 'fr'}) => MaterialApp(
        locale: Locale(langue),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light(const Color(0xFF07929C)),
        home: Scaffold(body: child),
      );

  tearDown(() => AppSelectable.debugOverride = null);

  group('KeyboardFocusRing', () {
    Widget page({bool enabled = true}) => MaterialApp(
          theme: AppTheme.light(const Color(0xFF07929C)),
          builder: (context, child) =>
              KeyboardFocusRing(enabled: enabled, child: child!),
          home: Scaffold(
            body: Column(
              children: [
                const TextField(key: Key('champ')),
                FilledButton(onPressed: () {}, child: const Text('Premier')),
                FilledButton(onPressed: () {}, child: const Text('Second')),
              ],
            ),
          ),
        );

    // Le calque existe toujours quand le widget est actif ; l'anneau n'y est
    // dessiné que si un peintre est posé.
    Finder dansAnneau() => find.byWidgetPredicate(
          (w) =>
              w is CustomPaint &&
              w.key == KeyboardFocusRing.ringKey &&
              w.painter != null,
          description: 'anneau de focus dessiné',
        );

    Future<void> tab(WidgetTester tester) async {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }

    bool entoure(WidgetTester tester, String libelle) {
      final ring = tester.widget<CustomPaint>(dansAnneau()).painter!
          as FocusRingPainter;
      final bouton = tester.getRect(find.widgetWithText(FilledButton, libelle));
      final rect = ring.rect;
      return rect.overlaps(bouton) &&
          (rect.center - bouton.center).distance < 1;
    }

    testWidgets('entoure le bouton atteint au clavier, dans l’ordre de lecture',
        (tester) async {
      await tester.pumpWidget(page());
      expect(dansAnneau(), findsNothing);

      await tab(tester); // champ de saisie : pas d'anneau, sa bordure suffit
      expect(dansAnneau(), findsNothing);

      await tab(tester);
      expect(dansAnneau(), findsOneWidget);
      expect(entoure(tester, 'Premier'), isTrue);

      await tab(tester);
      expect(entoure(tester, 'Second'), isTrue);
    });

    testWidgets('disparaît dès qu’on reprend la souris ou le doigt',
        (tester) async {
      await tester.pumpWidget(page());
      await tab(tester);
      await tab(tester);
      expect(dansAnneau(), findsOneWidget);

      await tester.tap(find.text('Second'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(dansAnneau(), findsNothing);
    });

    testWidgets('inactif hors web : aucun anneau', (tester) async {
      await tester.pumpWidget(page(enabled: false));
      await tab(tester);
      await tab(tester);
      expect(dansAnneau(), findsNothing);
    });
  });

  group('SubmitOnEnter', () {
    Future<void> entree(WidgetTester tester) async {
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
    }

    testWidgets('Entrée dans un champ d’une ligne valide le formulaire',
        (tester) async {
      var validations = 0;
      await tester.pumpWidget(app(SubmitOnEnter(
        onSubmit: () => validations++,
        child: const TextField(),
      )));
      await tester.tap(find.byType(TextField));
      await tester.pump();
      await entree(tester);
      expect(validations, 1);
    });

    testWidgets('sans effet dans un champ multiligne, sur un bouton, ou '
        'pendant l’envoi', (tester) async {
      var validations = 0;
      var annulations = 0;
      VoidCallback? action = () => validations++;
      late StateSetter rebuild;
      await tester.pumpWidget(app(StatefulBuilder(
        builder: (context, setState) {
          rebuild = setState;
          return SubmitOnEnter(
            onSubmit: action,
            child: Column(
              children: [
                const TextField(key: Key('note'), maxLines: 3),
                const TextField(key: Key('titre')),
                const NoSubmitOnEnter(child: TextField(key: Key('liste'))),
                TextButton(
                  onPressed: () => annulations++,
                  child: const Text('Annuler'),
                ),
              ],
            ),
          );
        },
      )));

      await tester.tap(find.byKey(const Key('note')));
      await tester.pump();
      await entree(tester);
      expect(validations, 0);

      await tester.tap(find.byKey(const Key('liste')));
      await tester.pump();
      await entree(tester);
      expect(validations, 0);

      // Bouton au focus : Entrée l'active, lui, et ne valide pas le formulaire.
      Focus.of(tester.element(find.text('Annuler'))).requestFocus();
      await tester.pump();
      await entree(tester);
      expect(validations, 0);
      expect(annulations, 1);

      rebuild(() => action = null);
      await tester.pump();
      await tester.tap(find.byKey(const Key('titre')));
      await tester.pump();
      await entree(tester);
      expect(validations, 0);
    });

    testWidgets('écran de connexion : Entrée lance la connexion',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
        locale: const Locale('fr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const LoginScreen(),
      ));
      await tester.pump();
      await tester.tap(find.byType(TextField).first);
      await tester.pump();
      await entree(tester);
      await tester.pump(const Duration(milliseconds: 500));
      // Champs vides : la validation de `_login` répond, preuve qu'il a été
      // appelé.
      expect(find.text('Veuillez remplir tous les champs'), findsOneWidget);
    });

    testWidgets('feuille d’ajout de contact : Entrée enregistre',
        (tester) async {
      final contacts = _Contacts();
      await tester.pumpWidget(ChangeNotifierProvider<ContactProvider>.value(
        value: contacts,
        child: app(Builder(
          builder: (context) => TextButton(
            onPressed: () => AddContactBottomSheet.show(context),
            child: const Text('ouvrir'),
          ),
        )),
      ));
      await tester.tap(find.text('ouvrir'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, 'awa01');
      await tester.pump();
      await entree(tester);
      await tester.pumpAndSettle();
      expect(contacts.appels, 1);
    });

    testWidgets(
        'dialogue à champ : Entrée actionne le bouton principal, pas '
        '« Annuler »', (tester) async {
      var enregistrements = 0;
      var annulations = 0;
      await tester.pumpWidget(app(Builder(
        builder: (context) => TextButton(
          onPressed: () => showDialog<void>(
            context: context,
            builder: (ctx) => SubmitDialogOnEnter(
              child: AlertDialog(
                content: const TextField(),
                actions: [
                  TextButton(
                    onPressed: () => annulations++,
                    child: const Text('Annuler'),
                  ),
                  TextButton(
                    onPressed: () => enregistrements++,
                    child: const Text('Enregistrer'),
                  ),
                ],
              ),
            ),
          ),
          child: const Text('ouvrir'),
        ),
      )));
      await tester.tap(find.text('ouvrir'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField));
      await tester.pump();
      await entree(tester);
      expect(enregistrements, 1);
      expect(annulations, 0);
    });

    testWidgets('dialogue à champ : bouton principal désactivé, Entrée sans '
        'effet', (tester) async {
      var annulations = 0;
      await tester.pumpWidget(app(SubmitDialogOnEnter(
        child: Column(
          children: [
            const TextField(),
            TextButton(
              onPressed: () => annulations++,
              child: const Text('Annuler'),
            ),
            const TextButton(onPressed: null, child: Text('Activer')),
          ],
        ),
      )));
      await tester.tap(find.byType(TextField));
      await tester.pump();
      await entree(tester);
      expect(annulations, 0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('dialogue d’identité du profil : Entrée enregistre',
        (tester) async {
      final profil = ProfileProvider();
      await tester.pumpWidget(ChangeNotifierProvider<ProfileProvider>.value(
        value: profil,
        child: app(Builder(
          builder: (context) => TextButton(
            onPressed: () => showEditNameDialog(context),
            child: const Text('ouvrir'),
          ),
        )),
      ));
      await tester.tap(find.text('ouvrir'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, 'Awa');
      await tester.pump();
      await entree(tester);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(profil.profile.firstName, 'Awa');
    });
  });

  group('Texte sélectionnable', () {
    testWidgets('un montant hors d’un élément cliquable est sélectionnable '
        'sur le web', (tester) async {
      AppSelectable.debugOverride = true;
      await tester.pumpWidget(app(const AmountText(1500, currency: 'XAF')));
      expect(find.byType(SelectionArea), findsOneWidget);
    });

    testWidgets('un montant dans une ligne cliquable laisse le clic à la ligne',
        (tester) async {
      AppSelectable.debugOverride = true;
      var clics = 0;
      await tester.pumpWidget(app(AppListRow(
        title: 'Loyer',
        onTap: () => clics++,
        trailing: const AmountText(45000, currency: 'XAF'),
      )));
      expect(find.byType(SelectionArea), findsNothing);
      await tester.tap(find.byType(AmountText));
      expect(clics, 1);
    });

    testWidgets('une ligne marquée sélectionnable l’est, sauf si elle est '
        'cliquable', (tester) async {
      AppSelectable.debugOverride = true;
      await tester.pumpWidget(app(Column(
        children: [
          const AppListRow(
            title: 'Identifiant',
            subtitle: 'awa01',
            selectable: true,
          ),
          AppListRow(title: 'Ouvrir', selectable: true, onTap: () {}),
          const AppListRow(title: 'Simple', subtitle: 'texte'),
        ],
      )));
      expect(
        find.ancestor(
            of: find.text('awa01'), matching: find.byType(SelectionArea)),
        findsOneWidget,
      );
      expect(
        find.ancestor(
            of: find.text('Ouvrir'), matching: find.byType(SelectionArea)),
        findsNothing,
      );
      expect(
        find.ancestor(
            of: find.text('Simple'), matching: find.byType(SelectionArea)),
        findsNothing,
      );
    });

    testWidgets('la zone sélectionnable n’est pas un arrêt de tabulation',
        (tester) async {
      AppSelectable.debugOverride = true;
      await tester.pumpWidget(app(Column(
        children: [
          const AmountText(1500, currency: 'XAF'),
          TextButton(onPressed: () {}, child: const Text('Suite')),
        ],
      )));
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(Focus.of(tester.element(find.text('Suite'))).hasPrimaryFocus,
          isTrue);
    });

    testWidgets('sur mobile, rien ne change', (tester) async {
      await tester.pumpWidget(app(const Column(
        children: [
          AmountText(1500, currency: 'XAF'),
          AppListRow(title: 'Identifiant', subtitle: 'awa01', selectable: true),
        ],
      )));
      expect(find.byType(SelectionArea), findsNothing);
    });
  });

  group('WebAppFrame', () {
    Future<double> largeurContenu(
      WidgetTester tester, {
      required Size fenetre,
      bool enabled = true,
    }) async {
      tester.view.physicalSize = fenetre;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      late double largeurLue;
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light(const Color(0xFF07929C)),
        builder: (context, child) =>
            WebAppFrame(enabled: enabled, child: child!),
        home: Builder(builder: (context) {
          largeurLue = MediaQuery.sizeOf(context).width;
          return const Scaffold(body: SizedBox.expand(key: Key('contenu')));
        }),
      ));
      final rendu = tester.getSize(find.byKey(const Key('contenu'))).width;
      // Les écrans qui lisent la largeur d'écran voient celle de la colonne.
      expect(largeurLue, rendu);
      return rendu;
    }

    testWidgets('grand écran : colonne centrée de 480 px', (tester) async {
      final largeur =
          await largeurContenu(tester, fenetre: const Size(1280, 800));
      expect(largeur, WebAppFrame.maxWidth);
      final rect = tester.getRect(find.byKey(const Key('contenu')));
      expect(rect.center.dx, 640);
    });

    testWidgets('fenêtre étroite : pleine largeur', (tester) async {
      expect(await largeurContenu(tester, fenetre: const Size(420, 800)), 420);
    });

    testWidgets('inactif hors web : pleine largeur même sur tablette',
        (tester) async {
      expect(
        await largeurContenu(tester,
            fenetre: const Size(1280, 800), enabled: false),
        1280,
      );
    });
  });

  group('Infobulles', () {
    testWidgets('le bouton d’affichage du mot de passe porte une infobulle '
        'qui suit son état', (tester) async {
      await tester.pumpWidget(MaterialApp(
        locale: const Locale('fr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const LoginScreen(),
      ));
      await tester.pump();
      expect(find.byTooltip('Afficher le mot de passe'), findsOneWidget);
      await tester.tap(find.byTooltip('Afficher le mot de passe'));
      await tester.pump();
      expect(find.byTooltip('Masquer le mot de passe'), findsOneWidget);
    });

    testWidgets('l’infobulle s’affiche au survol de la souris', (tester) async {
      await tester.pumpWidget(MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light(const Color(0xFF07929C)),
        home: const LoginScreen(),
      ));
      await tester.pump();
      final souris = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(souris.removePointer);
      await souris.addPointer(location: Offset.zero);
      await souris.moveTo(tester.getCenter(find.byTooltip('Show password')));
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('Show password'), findsOneWidget);
    });

    test('les nouveaux libellés existent en français et en anglais', () async {
      final fr = await AppLocalizations.delegate.load(const Locale('fr'));
      final en = await AppLocalizations.delegate.load(const Locale('en'));
      for (final l10n in [fr, en]) {
        for (final libelle in [
          l10n.showPassword,
          l10n.hidePassword,
          l10n.clearSearch,
          l10n.copyUsername,
          l10n.callAction,
          l10n.pickContactTooltip,
          l10n.deleteDigit,
          l10n.clearHistoryTooltip,
        ]) {
          expect(libelle, isNotEmpty);
        }
      }
      expect(fr.showPassword, isNot(en.showPassword));
    });
  });

  group('AppTappable', () {
    testWidgets('curseur main, clic, et activation au clavier',
        (tester) async {
      var appuis = 0;
      await tester.pumpWidget(app(Center(
        child: AppTappable(
          onTap: () => appuis++,
          child: const SizedBox(width: 80, height: 80, child: Text('Carte')),
        ),
      )));
      await tester.tap(find.text('Carte'));
      expect(appuis, 1);

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(appuis, 2);

      final souris = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(souris.removePointer);
      await souris.addPointer(location: Offset.zero);
      await souris.moveTo(tester.getCenter(find.text('Carte')));
      await tester.pump();
      expect(
        RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1),
        SystemMouseCursors.click,
      );
    });
  });

  group('AppScrollBehavior', () {
    test('glisser à la souris : activé sur le web seulement', () {
      expect(
        const AppScrollBehavior(mouseDrag: true).dragDevices,
        contains(PointerDeviceKind.mouse),
      );
      expect(
        const AppScrollBehavior(mouseDrag: false).dragDevices,
        isNot(contains(PointerDeviceKind.mouse)),
      );
    });
  });

  group('AppLoadingScreen', () {
    testWidgets('web : logo et barre, comme l’écran d’attente HTML',
        (tester) async {
      await tester.pumpWidget(app(const AppLoadingScreen(webStyle: true)));
      expect(find.byType(Image), findsOneWidget);
      expect(tester.getSize(find.byType(Image)).height, 96);
      expect(tester.getSize(find.byType(LinearProgressIndicator)),
          const Size(120, 4));
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('mobile : roue de chargement d’origine', (tester) async {
      await tester.pumpWidget(app(const AppLoadingScreen(webStyle: false)));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byType(Image), findsNothing);
    });
  });
}
