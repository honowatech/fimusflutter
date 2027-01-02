import 'dart:io';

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
import 'package:monitrack/providers/locale_provider.dart';
import 'package:monitrack/providers/notification_preferences_provider.dart';
import 'package:monitrack/providers/notification_provider.dart';
import 'package:monitrack/providers/product_provider.dart';
import 'package:monitrack/providers/profile_provider.dart';
import 'package:monitrack/providers/security_provider.dart';
import 'package:monitrack/providers/staff_provider.dart';
import 'package:monitrack/providers/theme_provider.dart';
import 'package:monitrack/screens/main_screen.dart';
import 'package:monitrack/screens/products_screen.dart';
import 'package:monitrack/screens/profile/dialogs/profile_type_dialogs.dart';
import 'package:monitrack/screens/profile_screen.dart';
import 'package:monitrack/services/alerts/alert_models.dart';
import 'package:monitrack/services/alerts/unsynced_probe.dart';
import 'package:monitrack/services/database_service.dart';
import 'package:monitrack/services/notification_permission_service.dart';
import 'package:monitrack/services/sync_service.dart';
import 'package:monitrack/utils/api_client.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'balance_test_helpers.dart';
import 'sync_fake_dio.dart';

/// Le module USSD a été retiré de l'app, sur tous les appareils. Les tables
/// USSD des bases existantes restent en place, sans être lues, modifiées ni
/// synchronisées.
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

  /// Toutes les cases de la barre du bas.
  final tousLesOnglets = find.byWidgetPredicate((w) =>
      w is Semantics &&
      w.properties.button == true &&
      w.properties.selected != null &&
      w.excludeSemantics);

  bool estActif(WidgetTester tester, String libelle) =>
      tester.widget<Semantics>(onglet(libelle)).properties.selected!;

  final mentionUssd = find.textContaining(RegExp('ussd', caseSensitive: false));

  group('navigation', () {
    for (final (nom, capacites) in [('mobile', mobile), ('web', web)]) {
      for (final type in const ['particulier', 'kiosque']) {
        testWidgets('$nom, profil $type : quatre onglets, aucune mention d’USSD',
            (tester) async {
          await monter(tester, capacites, type);

          const libelles = [
            'Dépenses',
            'Dettes & Créances',
            'Profil',
            'Accueil',
          ];
          expect(tousLesOnglets, findsNWidgets(libelles.length));
          expect(mentionUssd, findsNothing, reason: 'accueil');

          // Chaque onglet ouvre l'écran qu'il annonce.
          for (final libelle in libelles) {
            await tester.tap(onglet(libelle));
            await laisserFaire(tester);
            expect(estActif(tester, libelle), isTrue, reason: libelle);
            expect(mentionUssd, findsNothing, reason: libelle);
            expect(find.byType(ProfileScreen),
                libelle == 'Profil' ? findsOneWidget : findsNothing);
          }
          await demonter(tester);
        });
      }

      testWidgets('$nom, petit commerce : les produits gardent leur onglet',
          (tester) async {
        await monter(tester, capacites, 'petit_commerce');
        expect(tousLesOnglets, findsNWidgets(5));
        await tester.tap(onglet('Produits'));
        await laisserFaire(tester);
        expect(find.byType(ProductsScreen), findsOneWidget);
        await demonter(tester);
      });
    }

    testWidgets('changer de type de profil ne quitte pas l’onglet Profil',
        (tester) async {
      final profil = await monter(tester, mobile, 'particulier');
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
    testWidgets('le profil Kiosque reste proposé, sans parler d’USSD',
        (tester) async {
      await monter(tester, mobile, 'particulier',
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
      expect(mentionUssd, findsNothing);
      await demonter(tester);
    });

    test('aucun texte français ou anglais ne parle d’USSD', () {
      for (final langue in const ['fr', 'en']) {
        final textes = File('lib/l10n/app_$langue.arb').readAsStringSync();
        expect(textes.toLowerCase(), isNot(contains('ussd')), reason: langue);
      }
    });
  });

  group('permissions', () {
    test('l’app ne déclare plus appels, état du téléphone ni caméra', () {
      final manifeste =
          File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
      for (final permission in const [
        'CALL_PHONE',
        'READ_PHONE_STATE',
        'permission.CAMERA',
      ]) {
        expect(manifeste, isNot(contains(permission)));
      }
    });
  });

  group('données', () {
    const tables = ['telecom_operators', 'ussd_operations', 'ussd_history'];

    Future<Map<String, List<Map<String, Object?>>>> contenu() async {
      final db = await DatabaseService.instance.database;
      return {for (final t in tables) t: await db.query(t)};
    }

    /// Lignes laissées par une version qui avait encore le module, anciennes et
    /// jamais envoyées : une modification, une création et une suppression.
    Future<void> insererUssdEnAttente() async {
      final db = await DatabaseService.instance.database;
      const attente = {
        'is_synced': 0,
        'updated_at': '2026-01-01T10:00:00.000',
      };
      await db.insert('telecom_operators', {
        'id': 'perso-1',
        'name': 'Orange',
        'country': 'Cameroun',
        'sync_action': 'updated',
        ...attente,
      });
      await db.insert('ussd_operations', {
        'id': 'u-1',
        'name': 'Achat crédit',
        'provider': 'perso-1',
        'category': 'Crédit',
        'defaultTemplate': r'*150*${amount}#',
        'requiredFields': '["amount"]',
        'sync_action': 'created',
        ...attente,
      });
      await db.insert('ussd_history', {
        'id': 'h-1',
        'operationName': 'Solde',
        'providerName': 'MTN',
        'ussdCode': '*126#',
        'date': '2026-01-01T10:00:00.000',
        'sync_action': 'delete',
        ...attente,
      });
    }

    SyncService service() => SyncService()
      ..resetPushLock()
      ..clearConflicts();

    test('des lignes USSD en attente ne bloquent ni l’envoi ni la déconnexion',
        () async {
      await insererUssdEnAttente();
      final avant = await contenu();

      // Réseau coupé : le moindre envoi échouerait. La déconnexion n'efface
      // les données que si cet envoi réussit.
      final resultat = await service().push();

      expect(resultat.success, isTrue);
      expect(resultat.pushed, 0);
      expect(await contenu(), avant);
    });

    test('l’envoi d’une dépense n’emporte ni ne modifie les lignes USSD',
        () async {
      await insererUssdEnAttente();
      await insererDepense(operation('d-1', montant: 5000));
      final db = await DatabaseService.instance.database;
      await db.update('expenses', {'is_synced': 0});
      final avant = await contenu();

      Map<String, dynamic>? envoi;
      ApiClient.debugOverride(dioFeint((options) {
        envoi = Map<String, dynamic>.from(options.data as Map);
        return reponseJson(options, {'message': 'ok'});
      }));
      final resultat = await service().push();

      expect(resultat.pushed, 1);
      expect((envoi!['expenses'] as List).single['id'], 'd-1');
      expect(envoi!.keys.where(estUssd), isEmpty);
      expect(await contenu(), avant);
    });

    test('la réception ignore les données et suppressions USSD du serveur',
        () async {
      await insererUssdEnAttente();
      final avant = await contenu();

      ApiClient.debugOverride(dioFeint((options) => reponseJson(options, {
            'ussdOperations': [
              {'uuid': 'u-1', 'name': 'Autre nom', 'updated_at': '2026-12-01'},
              {'uuid': 'u-2', 'name': 'Transfert', 'provider': 'perso-1'},
            ],
            'ussdHistories': [
              {'uuid': 'h-2', 'operation_name': 'Solde'},
            ],
            'telecomOperators': [
              {'uuid': 'op-2', 'name': 'MTN', 'country': null},
            ],
            'deletions': {
              'ussd_operations': ['u-1'],
              'ussd_history': ['h-1'],
              'telecom_operators': ['perso-1'],
            },
          })));
      final sync = service();
      final resultat = await sync.pull();

      expect(resultat.success, isTrue, reason: resultat.error);
      expect(resultat.pulled, 0);
      expect(resultat.deleted, 0);
      expect(sync.conflicts, isEmpty);
      expect(await contenu(), avant);
    });

    test('des lignes USSD en attente ne déclenchent pas l’alerte', () async {
      await insererUssdEnAttente();
      expect(await const UnsyncedProbe().read(), const UnsyncedSnapshot.empty());
    });

    test('une dépense issue de l’USSD reste visible et modifiable', () async {
      await insererUssdEnAttente();
      await insererDepense(operation('d-1', montant: 5000));
      final depenses = ExpenseProvider();
      await depenses.loadData();
      expect(depenses.expenses.single.amount, 5000);

      await depenses.updateExpenseWithBalance(
        original: depenses.expenses.single,
        updated: operation('d-1', montant: 7000),
        accountProvider: AccountProvider(),
      );
      final db = await DatabaseService.instance.database;
      expect((await db.query('expenses')).single['amount'], 7000);
    });
  });
}

bool estUssd(String cle) {
  final c = cle.toLowerCase();
  return c.contains('ussd') || c.contains('operator');
}
