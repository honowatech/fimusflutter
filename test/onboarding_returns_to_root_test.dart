import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monitrack/l10n/app_localizations.dart';
import 'package:monitrack/providers/locale_provider.dart';
import 'package:monitrack/screens/onboarding_screen.dart';
import 'package:monitrack/utils/api_client.dart';
import 'package:monitrack/utils/app_routes.dart';
import 'package:monitrack/widgets/searchable_country_dropdown.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'sync_fake_dio.dart';

/// L'onboarding doit rendre la main à la racine de l'application (`_AuthGate`
/// dans `main.dart`). S'il empile un écran de connexion isolé, la première
/// connexion réussit mais l'écran ne change pas : `popUntil(isFirst)` reste
/// sur cet écran et plus rien n'écoute l'état d'authentification.
void main() {
  testWidgets('la fin de l’onboarding revient à la racine, qui suit l’état',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1.5;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    ApiClient.debugOverride(dioFeint((options) => reponseJson(options, [
          <String, dynamic>{'id': 7, 'name': 'Cameroun'},
        ])));

    // Remplace `_AuthGate` : une racine qui choisit l'écran selon un état.
    final connecte = ValueNotifier(false);
    addTearDown(connecte.dispose);
    final nav = GlobalKey<NavigatorState>();

    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => LocaleProvider(),
        child: MaterialApp(
          navigatorKey: nav,
          locale: const Locale('fr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          onGenerateRoute: AppRoutes.onGenerateRoute,
          home: ValueListenableBuilder<bool>(
            valueListenable: connecte,
            builder: (_, ok, _) =>
                Scaffold(body: Text(ok ? 'ACCUEIL' : 'CONNEXION')),
          ),
        ),
      ),
    );

    // Comme WelcomeScreen : l'onboarding prend la place de la racine.
    nav.currentState!.pushReplacement(
      MaterialPageRoute<void>(builder: (_) => const OnboardingScreen()),
    );
    await tester.pumpAndSettle();
    expect(find.text('CONNEXION'), findsNothing);

    final l10n = AppLocalizations.of(
        tester.element(find.byType(OnboardingScreen)))!;

    await tester.tap(find.text(l10n.onboardingContinue.toUpperCase()));
    await tester.pumpAndSettle();
    tester
        .widget<SearchableCountryDropdown<int>>(
            find.byType(SearchableCountryDropdown<int>))
        .onChanged!(7);
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.onboardingContinue.toUpperCase()));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.onboardingSkip));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(ElevatedButton).last);
    await tester.pumpAndSettle();

    expect(find.byType(OnboardingScreen), findsNothing);
    expect(find.text('CONNEXION'), findsOneWidget);

    connecte.value = true;
    await tester.pumpAndSettle();
    expect(find.text('ACCUEIL'), findsOneWidget);
  });
}
