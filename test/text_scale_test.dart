import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monitrack/config/app_environment.dart';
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
import 'package:monitrack/screens/add_expense_screen.dart';
import 'package:monitrack/screens/debt_screen.dart';
import 'package:monitrack/screens/expense_screen.dart';
import 'package:monitrack/screens/home_screen.dart';
import 'package:monitrack/screens/lock_screen.dart';
import 'package:monitrack/screens/main_screen.dart';
import 'package:monitrack/screens/login_screen.dart';
import 'package:monitrack/screens/notifications_screen.dart';
import 'package:monitrack/screens/password_reset_screen.dart';
import 'package:monitrack/screens/products_screen.dart';
import 'package:monitrack/screens/profile_screen.dart';
import 'package:monitrack/screens/register_screen.dart';
import 'package:monitrack/screens/scheduled_expenses_screen.dart';
import 'package:monitrack/screens/staff_screen.dart';
import 'package:monitrack/screens/ussd_screen.dart';
import 'package:monitrack/screens/welcome_screen.dart';
import 'package:monitrack/services/database_service.dart';
import 'package:monitrack/services/notification_permission_service.dart';
import 'package:monitrack/config/platform_capabilities.dart';
import 'package:monitrack/utils/app_theme.dart';
import 'package:monitrack/widgets/amount_text.dart';
import 'package:monitrack/widgets/app_feedback.dart';
import 'package:monitrack/widgets/app_list_row.dart';
import 'package:monitrack/widgets/app_pickers.dart';
import 'package:monitrack/widgets/empty_state.dart';
import 'package:monitrack/widgets/section_header.dart';
import 'package:monitrack/widgets/segmented_tabs.dart';
import 'package:monitrack/widgets/settings_section_card.dart';
import 'package:monitrack/widgets/skeleton.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Recette de la refonte visuelle (phase 6) : rendu des composants partagés et
/// des écrans les plus denses avec une grande taille de police système
/// (facteurs 1,3 et 2,0), en clair et en sombre, en français et en anglais.
///
/// Un débordement (« RenderFlex overflowed ») lève une exception pendant le
/// rendu : chaque cas vérifie qu'aucune n'a été levée. La police de test est
/// plus large que la police réelle (chaque caractère occupe un carré), donc
/// ces vérifications sont plus sévères que l'affichage sur un appareil.
void main() {
  const seed = Color(0xFF07929C);
  const scales = [1.0, 1.3, 2.0];
  // Petit téléphone d'entrée de gamme, en points logiques.
  const phone = Size(360, 720);

  Widget app(
    Widget home, {
    double scale = 1.0,
    Brightness brightness = Brightness.light,
    Locale locale = const Locale('fr'),
  }) =>
      MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: brightness == Brightness.light
            ? AppTheme.light(seed)
            : AppTheme.dark(seed),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: home,
      );

  Future<void> usePhone(WidgetTester tester, [Size size = phone]) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
  }

  /// Erreurs de rendu (débordements) relevées depuis le dernier appel, chacune
  /// avec le widget fautif et ses parents.
  final rendered = <String>[];
  FlutterExceptionHandler? previousHandler;

  /// Relève les erreurs de rendu jusqu'au prochain [drainErrors]. À appeler
  /// dans le corps du test : le cadre de test pose son propre gestionnaire au
  /// début de chaque test et vérifie qu'il est en place à la fin.
  void watchErrors() {
    if (previousHandler != null) return;
    rendered.clear();
    previousHandler = FlutterError.onError;
    FlutterError.onError = (details) {
      final text = [
        ...?details.informationCollector?.call(),
      ].map((node) => node.toStringDeep()).join('\n');
      // Chaîne des widgets parents, du fautif vers la racine.
      final chain = RegExp(r'debugCreator: (.+)').firstMatch(text)?.group(1);
      final culprit = chain?.split(' ← ').take(6).join(' ← ');
      rendered.add([
        details.exceptionAsString().split('\n').first,
        if (culprit != null) '($culprit)',
      ].join(' '));
    };
  }

  List<String> drainErrors(WidgetTester tester) {
    if (previousHandler != null) {
      FlutterError.onError = previousHandler;
      previousHandler = null;
    }
    final errors = [
      ...rendered,
      if (tester.takeException() case final Object error)
        error.toString().split('\n').first,
    ];
    rendered.clear();
    return errors;
  }

  group('composants partagés, grande police', () {
    /// Rend [build] pour chaque facteur de texte et chaque thème, et renvoie
    /// la liste des cas qui débordent.
    Future<void> expectNoOverflow(
      WidgetTester tester,
      Widget Function() build, {
      Size size = phone,
    }) async {
      await usePhone(tester, size);
      final failures = <String>[];
      for (final brightness in Brightness.values) {
        for (final scale in scales) {
          watchErrors();
          await tester.pumpWidget(app(
            Scaffold(body: SafeArea(child: build())),
            scale: scale,
            brightness: brightness,
          ));
          await tester.pump(const Duration(milliseconds: 300));
          for (final error in drainErrors(tester)) {
            failures.add('${brightness.name} ×$scale : $error');
          }
          // Arbre neuf à chaque cas : un objet de rendu ne signale son
          // débordement qu'une fois.
          await tester.pumpWidget(const SizedBox());
        }
      }
      expect(failures, isEmpty, reason: failures.join('\n'));
    }

    testWidgets('AppListRow : titre, sous-titre et montant longs',
        (tester) async {
      await expectNoOverflow(
        tester,
        () => ListView(
          children: [
            AppListRow(
              icon: Icons.shopping_bag_outlined,
              title: 'Approvisionnement du magasin principal de Douala',
              subtitle: 'Fournitures et marchandises · il y a 3 jours',
              trailing: const AmountText(
                -12500000,
                currency: 'XAF',
                tone: AmountTone.expense,
              ),
              onTap: () {},
            ),
            AppListRow(
              icon: Icons.lock_outline,
              title: 'Verrouillage par code',
              subtitle: 'Demander le code à chaque ouverture',
              trailing: Switch(value: true, onChanged: (_) {}),
            ),
            AppListRow(
              icon: Icons.delete_outline,
              title: 'Supprimer définitivement mon compte',
              destructive: true,
              onTap: () {},
            ),
            const AppListRow(
              title: 'Identifiant',
              subtitle: 'fimus-utilisateur-0123456789',
              titleTrailing: Chip(label: Text('Nouveau')),
            ),
          ],
        ),
      );
    });

    testWidgets('SectionHeader : titre long et action', (tester) async {
      await expectNoOverflow(
        tester,
        () => Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            children: [
              SectionHeader(
                'Dernières opérations enregistrées',
                actionLabel: 'Tout afficher',
                onAction: () {},
              ),
              const SectionHeader('Comptes'),
            ],
          ),
        ),
      );
    });

    testWidgets('EmptyState : pleine page et compact', (tester) async {
      await expectNoOverflow(
        tester,
        () => ListView(
          children: [
            EmptyState(
              title: 'Aucune dépense programmée pour le moment',
              message: 'Ajoutez vos charges récurrentes (loyer, abonnements) '
                  'pour être prévenu avant chaque échéance.',
              actionLabel: 'Programmer une dépense',
              actionIcon: Icons.add,
              onAction: () {},
            ),
            const EmptyState(
              compact: true,
              title: 'Aucun résultat',
              message: 'Essayez un autre mot-clé.',
            ),
          ],
        ),
      );
    });

    testWidgets('SegmentedTabs : piste et pastilles', (tester) async {
      await expectNoOverflow(
        tester,
        () => DefaultTabController(
          length: 4,
          child: Builder(
            builder: (context) => Column(
              children: [
                SegmentedTabs(
                  controller: DefaultTabController.of(context),
                  labels: const [
                    'Tableau de bord',
                    'Historique',
                    'Comptes',
                    'Catégories',
                  ],
                ),
                SegmentedTabs(
                  controller: DefaultTabController.of(context),
                  scrollable: true,
                  labels: const [
                    'Tableau de bord',
                    'Historique',
                    'Comptes',
                    'Catégories',
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    });

    testWidgets(
        'SegmentedTabs : le libellé tient dans la hauteur du segment '
        'même à ×2', (tester) async {
      await usePhone(tester);
      watchErrors();
      await tester.pumpWidget(app(
        Scaffold(
          body: DefaultTabController(
            length: 2,
            child: Builder(
              builder: (context) => SegmentedTabs(
                controller: DefaultTabController.of(context),
                labels: const ['Dettes', 'Créances'],
              ),
            ),
          ),
        ),
        scale: 2.0,
      ));
      final label = tester.getSize(find.text('Dettes'));
      // Piste de 40 px, moins 3 px de marge intérieure en haut et en bas.
      expect(label.height, lessThanOrEqualTo(34));
    });

    testWidgets('AmountText : trois tailles dans une largeur étroite',
        (tester) async {
      await expectNoOverflow(
        tester,
        () => const Padding(
          padding: EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AmountText(123456789, currency: 'XAF', size: AmountSize.large),
              AmountText(-9876543.21,
                  currency: 'EUR',
                  decimalPlaces: 2,
                  tone: AmountTone.bySign,
                  signed: true),
              AmountText(1500,
                  currency: 'XAF',
                  size: AmountSize.small,
                  approximate: true),
            ],
          ),
        ),
        size: const Size(320, 640),
      );
    });

    testWidgets('SettingsSectionCard avec lignes de réglage', (tester) async {
      await expectNoOverflow(
        tester,
        () => ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            SettingsSectionCard(
              title: 'Sécurité et confidentialité',
              children: [
                AppListRow(
                  icon: Icons.fingerprint,
                  title: 'Déverrouillage biométrique',
                  subtitle: 'Empreinte ou reconnaissance faciale',
                  trailing: Switch(value: false, onChanged: (_) {}),
                ),
                AppListRow(
                  icon: Icons.password,
                  title: 'Modifier le code de verrouillage',
                  onTap: () {},
                ),
              ],
            ),
          ],
        ),
      );
    });

    testWidgets('squelettes de chargement', (tester) async {
      await expectNoOverflow(tester, () => const SkeletonList());
    });

    testWidgets('toasts des quatre tons', (tester) async {
      await usePhone(tester);
      for (final scale in scales) {
        for (final kind in AppToastKind.values) {
          watchErrors();
          await tester.pumpWidget(app(
            Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => showAppToast(
                    context,
                    'La synchronisation a échoué : vérifiez votre connexion '
                    'puis réessayez.',
                    kind: kind,
                    actionLabel: 'Rétablir',
                    onAction: () {},
                  ),
                  child: const Text('ouvrir'),
                ),
              ),
            ),
            scale: scale,
          ));
          await tester.tap(find.text('ouvrir'));
          await tester.pumpAndSettle();
          expect(drainErrors(tester), isEmpty, reason: '${kind.name} ×$scale');
          expect(find.text('Rétablir'), findsOneWidget);
          // Laisse le toast se fermer avant le cas suivant.
          await tester.pumpWidget(const SizedBox());
        }
      }
    });

    testWidgets('dialogue de confirmation à libellés longs', (tester) async {
      await usePhone(tester);
      for (final brightness in Brightness.values) {
        for (final scale in scales) {
          watchErrors();
          await tester.pumpWidget(app(
            Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => showAppConfirm(
                    context,
                    title: 'Supprimer définitivement cette opération ?',
                    message: 'Le solde du compte lié sera recalculé. Cette '
                        'action ne peut pas être annulée.',
                    confirmLabel: 'Supprimer définitivement',
                    destructive: true,
                    icon: Icons.delete_outline,
                  ),
                  child: const Text('ouvrir'),
                ),
              ),
            ),
            scale: scale,
            brightness: brightness,
          ));
          await tester.tap(find.text('ouvrir'));
          await tester.pumpAndSettle();
          expect(drainErrors(tester), isEmpty,
              reason: '${brightness.name} ×$scale');
          expect(find.text('Supprimer définitivement'), findsOneWidget);
          await tester.pumpWidget(const SizedBox());
        }
      }
    });

    testWidgets('champ et feuille de sélection', (tester) async {
      await usePhone(tester);
      const options = [
        AppSelectOption(value: 'a', label: 'Alimentation et courses du foyer'),
        AppSelectOption(value: 'b', label: 'Transport'),
        AppSelectOption(value: 'c', label: 'Abonnements et télécommunications'),
      ];
      for (final scale in scales) {
        watchErrors();
        await tester.pumpWidget(app(
          Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: AppSelectField<String>(
                options: options,
                value: 'a',
                onChanged: (_) {},
                decoration: const InputDecoration(labelText: 'Catégorie'),
                sheetTitle: 'Choisir une catégorie',
              ),
            ),
          ),
          scale: scale,
        ));
        await tester.pump();
        expect(drainErrors(tester), isEmpty, reason: 'champ ×$scale');
        await tester.tap(find.byType(AppSelectField<String>));
        await tester.pumpAndSettle();
        expect(drainErrors(tester), isEmpty, reason: 'feuille ×$scale');
        expect(find.text('Transport'), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
      }
    });
  });

  group('écrans, grande police', () {
    setUpAll(() async {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      await DatabaseService.instance
          .switchDatabase(name: inMemoryDatabasePath);
    });

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await DatabaseService.instance.clearDevDatabase();
    });

    // Canaux natifs absents de l'environnement de test : réponses vides.
    setUp(() {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      for (final channel in const [
        'plugins.it_nomads.com/flutter_secure_storage',
        'dev.fluttercommunity.plus/connectivity',
        'dev.fluttercommunity.plus/connectivity_status',
      ]) {
        messenger.setMockMethodCallHandler(
            MethodChannel(channel), (call) async => null);
      }
    });

    // Les fournisseurs vivent hors de l'arbre : leurs chargements asynchrones
    // peuvent aboutir après le démontage de l'écran sans toucher un objet
    // déjà libéré.
    Widget withProviders(Widget child) => MultiProvider(
          providers: [
            ChangeNotifierProvider.value(
                value: AppConfigProvider(AppEnvironment.preproduction)),
            Provider<PlatformCapabilities>.value(
                value: PlatformCapabilities.current),
            ChangeNotifierProvider.value(value: AuthProvider()),
            ChangeNotifierProvider.value(value: SecurityProvider()),
            ChangeNotifierProvider.value(value: UssdProvider()),
            ChangeNotifierProvider.value(value: HistoryProvider()),
            ChangeNotifierProvider.value(value: ExpenseProvider()),
            ChangeNotifierProvider.value(value: ProfileProvider()),
            ChangeNotifierProvider.value(value: AccountProvider()),
            ChangeNotifierProvider.value(value: ContactProvider()),
            ChangeNotifierProvider.value(value: LocaleProvider()),
            ChangeNotifierProvider.value(value: ThemeProvider()),
            ChangeNotifierProvider.value(value: NotificationProvider()),
            ChangeNotifierProvider.value(
                value: NotificationPreferencesProvider()),
            ChangeNotifierProvider.value(
                value: NotificationPermissionService()),
            ChangeNotifierProvider.value(value: AlertSettingsProvider()),
            ChangeNotifierProvider.value(value: ProductProvider()),
            ChangeNotifierProvider.value(value: StaffProvider()),
          ],
          child: child,
        );

    /// Laisse aboutir les lectures de la base (asynchrone réel, hors de
    /// l'horloge simulée des tests) puis rend les images qui en découlent.
    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 4; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 60)));
        await tester.pump(const Duration(milliseconds: 250));
      }
    }

    final screens = <String, Widget Function()>{
      'bienvenue': () => const WelcomeScreen(),
      'connexion': () => const LoginScreen(),
      'inscription': () => const RegisterScreen(),
      'mot de passe oublié': () => const PasswordResetScreen(),
      'verrouillage': () => const LockScreen(),
      'accueil': () => const HomeScreen(),
      'dépenses': () => ExpenseScreen(),
      'ajout de dépense': () => const AddExpenseScreen(),
      'dettes': () => DebtScreen(),
      'USSD': () => const UssdScreen(),
      'produits': () => const ProductsScreen(),
      'équipe': () => const StaffScreen(),
      'dépenses programmées': () => const ScheduledExpensesScreen(),
      'notifications': () => const NotificationsScreen(),
      'profil': () => const ProfileScreen(),
      'navigation principale': () => MainScreen(),
    };

    for (final screen in screens.entries) {
      testWidgets('${screen.key} : aucun débordement à ×1,3 et ×2, FR et EN',
          (tester) async {
        await usePhone(tester);
        final failures = <String>[];
        for (final locale in const [Locale('fr'), Locale('en')]) {
          for (final scale in const [1.3, 2.0]) {
            watchErrors();
            await tester.pumpWidget(withProviders(app(
              screen.value(),
              scale: scale,
              locale: locale,
            )));
            await settle(tester);
            for (final error in drainErrors(tester)) {
              failures.add('${locale.languageCode} ×$scale : $error');
            }
            await tester.pumpWidget(const SizedBox());
            await settle(tester);
            drainErrors(tester);
          }
        }
        expect(failures, isEmpty, reason: failures.join('\n'));
      });
    }
  });
}
