import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:monitrack/l10n/app_localizations.dart';
import 'package:monitrack/providers/auth_provider.dart';
import 'package:monitrack/providers/security_provider.dart';
import 'package:monitrack/screens/lock_screen.dart';
import 'package:monitrack/utils/background_lock_timer.dart';
import 'package:monitrack/widgets/lock_cover.dart';

/// Le verrou PIN ne se déclenchait jamais au retour dans l'app.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('BackgroundLockTimer', () {
    final depart = DateTime(2027, 1, 1, 12);

    bool allerRetour(Duration absence, {bool unlocked = true}) {
      final timer = BackgroundLockTimer();
      for (final etat in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        timer.shouldLock(etat, unlocked: unlocked, now: depart);
      }
      final retour = depart.add(absence);
      for (final etat in [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
      ]) {
        timer.shouldLock(etat, unlocked: unlocked, now: retour);
      }
      return timer.shouldLock(AppLifecycleState.resumed,
          unlocked: unlocked, now: retour);
    }

    test('verrouille après 15 s malgré le passage par inactive au retour', () {
      expect(allerRetour(const Duration(seconds: 15)), isTrue);
      expect(allerRetour(const Duration(minutes: 5)), isTrue);
    });

    test('ne verrouille pas pour une courte absence', () {
      expect(allerRetour(const Duration(seconds: 14)), isFalse);
    });

    test('ne mesure rien quand l’app est déjà verrouillée', () {
      expect(allerRetour(const Duration(minutes: 5), unlocked: false), isFalse);
    });
  });

  testWidgets('le verrou recouvre un écran ouvert et rend la saisie intacte',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    final security = SecurityProvider();
    // Le hachage du PIN tourne dans un isolat : temps réel nécessaire.
    await tester.runAsync(() => security.enableAppLock('0000'));
    final navigatorKey = GlobalKey<NavigatorState>();

    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: security),
        ChangeNotifierProvider(create: (_) => AuthProvider()),
      ],
      child: MaterialApp(
        navigatorKey: navigatorKey,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Text('accueil'),
      ),
    ));
    navigatorKey.currentState!.push(MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: TextField())));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'saisie en cours');

    var retire = false;
    LockCover.show(navigatorKey.currentState!)
        .whenComplete(() => retire = true);
    security.lockApp();
    await tester.pump();
    await tester.pump();
    expect(find.byType(LockScreen), findsOneWidget);
    expect(find.text('saisie en cours'), findsNothing);

    await navigatorKey.currentState!.maybePop();
    await tester.pump();
    expect(find.byType(LockScreen), findsOneWidget,
        reason: 'le bouton retour ne lève pas le verrou');

    security.setUnlocked(true);
    await tester.pumpAndSettle();
    expect(find.byType(LockScreen), findsNothing);
    expect(find.text('saisie en cours'), findsOneWidget);
    expect(retire, isTrue);
  });
}
