import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monitrack/config/app_environment.dart';
import 'package:monitrack/config/platform_capabilities.dart';
import 'package:monitrack/l10n/app_localizations.dart';
import 'package:monitrack/providers/account_provider.dart';
import 'package:monitrack/providers/alert_settings_provider.dart';
import 'package:monitrack/providers/app_config_provider.dart';
import 'package:monitrack/providers/auth_provider.dart';
import 'package:monitrack/providers/contact_provider.dart';
import 'package:monitrack/providers/expense_provider.dart';
import 'package:monitrack/providers/history_provider.dart';
import 'package:monitrack/providers/locale_provider.dart';
import 'package:monitrack/providers/notification_preferences_provider.dart';
import 'package:monitrack/providers/notification_provider.dart';
import 'package:monitrack/providers/product_provider.dart';
import 'package:monitrack/providers/profile_provider.dart';
import 'package:monitrack/providers/security_provider.dart';
import 'package:monitrack/providers/staff_provider.dart';
import 'package:monitrack/providers/theme_provider.dart';
import 'package:monitrack/providers/ussd_provider.dart';
import 'package:monitrack/screens/main_screen.dart';
import 'package:monitrack/screens/products_screen.dart';
import 'package:monitrack/screens/profile/dialogs/profile_type_dialogs.dart';
import 'package:monitrack/screens/profile/profile_operators_section.dart';
import 'package:monitrack/screens/profile_screen.dart';
import 'package:monitrack/screens/ussd_screen.dart';
import 'package:monitrack/services/database_service.dart';
import 'package:monitrack/services/notification_permission_service.dart';
import 'package:monitrack/services/sync_service.dart';
import 'package:monitrack/utils/api_client.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'balance_test_helpers.dart';
import 'sync_fake_dio.dart';

/// Un navigateur ne compose pas de code USSD : le module est absent de la
/// version web, et inchangé sur mobile. Les données USSD, elles, appartiennent
/// au mobile : le web les reçoit sans les modifier.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(initialiserSqfliteFfi);

  setUp(() async {
    couperLeReseau();
    SharedPreferences.setMockInitialValues({});
    await preparerBase();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final canal in const [
      'plugins.it_nomads.com/flutter_secure_storage',
      'dev.fluttercommunity.plus/connectivity',
      'dev.fluttercommunity.plus/connectivity_status',
    ]) {
      messenger.setMockMethodCallHandler(
          MethodChannel(canal), (call) async => null);
    }
  });

  tearDown(ApiClient.debugReset);

  const web = PlatformCapabilities.web;
  const mobile = PlatformCapabilities.native;

  /// Laisse aboutir les lectures de la base, puis rend les images.
  Future<void> laisserFaire(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 60)));
      await tester.pump(const Duration(milliseconds: 250));
    }
  }

  /// Monte [ecran] avec les capacités et le type de profil donnés.
  Future<ProfileProvider> monter(
    WidgetTester tester,
    PlatformCapabilities capacites,
    String type, {
    Widget? ecran,
  }) async {
    tester.view.physicalSize = const Size(430, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final profil = ProfileProvider();
    await tester.runAsync(
        () => profil.updateProfile(profil.profile.copyWith(type: type)));
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider.value(
            value: AppConfigProvider(AppEnvironment.preproduction)),
        Provider<PlatformCapabilities>.value(value: capacites),
        ChangeNotifierProvider.value(value: AuthProvider()),
        ChangeNotifierProvider.value(value: SecurityProvider()),
        ChangeNotifierProvider.value(
            value: UssdProvider(enabled: capacites.canDialUssd)),
        ChangeNotifierProvider.value(value: HistoryProvider()),
        ChangeNotifierProvider.value(value: ExpenseProvider()),
        ChangeNotifierProvider.value(value: profil),
        ChangeNotifierProvider.value(value: AccountProvider()),
        ChangeNotifierProvider.value(value: ContactProvider()),
        ChangeNotifierProvider.value(value: LocaleProvider()),
        ChangeNotifierProvider.value(value: ThemeProvider()),
        ChangeNotifierProvider.value(value: NotificationProvider()),
        ChangeNotifierProvider.value(value: NotificationPreferencesProvider()),
        ChangeNotifierProvider.value(value: NotificationPermissionService()),
        ChangeNotifierProvider.value(value: AlertSettingsProvider()),
        ChangeNotifierProvider.value(value: ProductProvider()),
        ChangeNotifierProvider.value(value: StaffProvider()),
      ],
      child: MaterialApp(
        locale: const Locale('fr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        // Thème par défaut : celui de l'app télécharge sa police.
        theme: ThemeData(useMaterial3: true),
        home: ecran ?? MainScreen(),
      ),
    ));
    await laisserFaire(tester);
    return profil;
  }

  Future<void> demonter(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await laisserFaire(tester);
  }

  /// Case de la barre du bas portant ce libellé.
  Finder onglet(String libelle) => find.byWidgetPredicate((w) =>
      w is Semantics &&
      w.properties.button == true &&
      w.properties.selected != null &&
      w.properties.label == libelle);

  bool estActif(WidgetTester tester, String libelle) =>
      tester.widget<Semantics>(onglet(libelle)).properties.selected!;

  final mentionUssd = find.textContaining(RegExp('ussd', caseSensitive: false));

  group('navigation', () {
    for (final type in const ['particulier', 'kiosque']) {
      testWidgets('web, profil $type : aucun accès à l’USSD', (tester) async {
        await monter(tester, web, type);

        expect(onglet('USSD'), findsNothing);
        expect(mentionUssd, findsNothing, reason: 'accueil');

        // Chaque onglet restant ouvre l'écran qu'il annonce.
        for (final libelle in const [
          'Dépenses',
          'Dettes & Créances',
          'Profil',
          'Accueil',
        ]) {
          await tester.tap(onglet(libelle));
          await laisserFaire(tester);
          expect(estActif(tester, libelle), isTrue, reason: libelle);
          expect(find.byType(UssdScreen), findsNothing);
          expect(mentionUssd, findsNothing, reason: libelle);
          expect(find.byType(ProfileScreen),
              libelle == 'Profil' ? findsOneWidget : findsNothing);
          if (libelle == 'Profil') {
            expect(find.byType(ProfileOperatorsSection), findsNothing);
          }
        }
        await demonter(tester);
      });

      testWidgets('Android, profil $type : onglet, raccourci et opérateurs',
          (tester) async {
        await monter(tester, mobile, type);

        expect(onglet('USSD'), findsOneWidget);
        // Le raccourci de l'accueil mène à l'onglet.
        await tester.tap(find.descendant(
            of: find.byType(PageView).first, matching: find.text('USSD')));
        await laisserFaire(tester);
        expect(estActif(tester, 'USSD'), isTrue);
        expect(find.byType(UssdScreen), findsOneWidget);

        await tester.tap(onglet('Profil'));
        await laisserFaire(tester);
        expect(find.byType(ProfileOperatorsSection), findsOneWidget);
        await demonter(tester);
      });
    }

    testWidgets('web, petit commerce : les produits gardent leur onglet',
        (tester) async {
      await monter(tester, web, 'petit_commerce');
      expect(onglet('USSD'), findsNothing);
      await tester.tap(onglet('Produits'));
      await laisserFaire(tester);
      expect(find.byType(ProductsScreen), findsOneWidget);
      await demonter(tester);
    });

    testWidgets('web : changer de type de profil ne quitte pas l’onglet Profil',
        (tester) async {
      final profil = await monter(tester, web, 'particulier');
      await tester.tap(onglet('Profil'));
      await laisserFaire(tester);
      final etat = tester.state(find.byType(ProfileScreen));

      // Aller (un onglet de plus), puis retour (un de moins).
      for (final type in const ['petit_commerce', 'kiosque']) {
        await tester.runAsync(
            () => profil.updateProfile(profil.profile.copyWith(type: type)));
        await tester.pump();
        expect(estActif(tester, 'Profil'), isTrue, reason: type);
        expect(tester.state(find.byType(ProfileScreen)), same(etat),
            reason: '$type : l’écran garde son état');
        await laisserFaire(tester);
        expect(estActif(tester, 'Profil'), isTrue, reason: type);
        expect(find.byType(ProductsScreen), findsNothing);
      }
      await demonter(tester);
    });
  });

  group('textes', () {
    for (final (nom, capacites, attendu) in [
      ('web', web, findsNothing),
      ('Android', mobile, findsOneWidget),
    ]) {
      testWidgets('$nom : description du profil Kiosque', (tester) async {
        await monter(tester, capacites, 'particulier',
            ecran: Builder(
              builder: (context) => TextButton(
                onPressed: () => showProfileChangeConfirmation(context,
                    targetType: 'kiosque'),
                child: const Text('ouvrir'),
              ),
            ));
        await tester.tap(find.text('ouvrir'));
        await tester.pumpAndSettle();
        expect(find.textContaining('tenue de caisse'), findsOneWidget);
        expect(mentionUssd, attendu);
        await demonter(tester);
      });
    }
  });

  group('données', () {
    const tables = ['telecom_operators', 'ussd_operations', 'ussd_history'];

    Future<Map<String, List<Map<String, Object?>>>> contenu() async {
      final db = await DatabaseService.instance.database;
      return {for (final t in tables) t: await db.query(t)};
    }

    /// Lignes que le chargement mobile réécrit, désactive ou supprime.
    Future<void> insererDonneesMobile() async {
      final db = await DatabaseService.instance.database;
      for (final (id, nom) in const [
        ('op_mtn', 'MTN'),
        ('perso-1', 'Orange'),
      ]) {
        await db.insert('telecom_operators', {
          'id': id,
          'name': nom,
          'country': 'Cameroun',
          'is_synced': 1,
          'sync_action': 'updated',
        });
        await db.insert('ussd_operations', {
          'id': '$id-credit',
          'name': 'Achat crédit',
          'provider': id,
          'category': 'Crédit',
          'defaultTemplate': r'*150*${amount}#',
          'customTemplate': r'*150*${amount}#',
          'requiredFields': '["amount"]',
          'is_synced': 1,
          'sync_action': 'updated',
        });
      }
      await db.insert('ussd_history', {
        'id': 'h-1',
        'operationName': 'Solde',
        'providerName': 'MTN',
        'ussdCode': '*126#',
        'date': '2026-12-01T10:00:00',
        'is_synced': 1,
        'sync_action': 'updated',
      });
    }

    test('le web ne modifie aucune ligne USSD et n’en charge aucune', () async {
      await insererDonneesMobile();
      final avant = await contenu();

      final ussd = UssdProvider(enabled: false);
      await ussd.loadData();
      await ussd.refreshCountryUssd('Cameroun');

      expect(ussd.operators, isEmpty);
      expect(ussd.operations, isEmpty);
      expect(await contenu(), avant);
    });

    test('témoin : le chargement mobile, lui, réécrit ces mêmes lignes',
        () async {
      await insererDonneesMobile();
      final avant = await contenu();
      final ussd = UssdProvider();
      await ussd.loadData();
      expect(ussd.operators, isNotEmpty);
      expect(await contenu(), isNot(avant));
    });

    test('la synchronisation web reçoit l’USSD et n’en renvoie rien', () async {
      final envois = <Object?>[];
      ApiClient.debugOverride(dioFeint((options) {
        if (options.path.contains('push')) {
          envois.add(options.data);
          return reponseJson(options, {'success': true});
        }
        return reponseJson(options, {
          'ussdOperations': [
            {
              'uuid': 'u-1',
              'name': 'Transfert',
              'provider': 'perso-1',
              'category': 'Transfert',
              'default_template': '*126*{amount}#',
              'custom_template': '*126*{amount}#',
              'required_fields': ['amount'],
            },
          ],
        });
      }));
      final sync = SyncService()..resetPushLock();
      expect((await sync.pull()).success, isTrue);
      await UssdProvider(enabled: false).loadData();

      final ligne = (await contenu())['ussd_operations']!.single;
      expect(ligne['id'], 'u-1');
      expect(ligne['is_synced'], 1);

      await sync.push();
      for (final envoi in envois) {
        expect((envoi as Map)['ussdOperations'] ?? const [], isEmpty);
      }
    });

    test('une dépense enregistrée depuis l’USSD reste une opération', () async {
      await insererDepense(operation('d-1', montant: 5000));
      await UssdProvider(enabled: false).loadData();
      final depenses = ExpenseProvider();
      await depenses.loadData();
      expect(depenses.expenses.single.id, 'd-1');
      expect(depenses.expenses.single.amount, 5000);
    });
  });
}
