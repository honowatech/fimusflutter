import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:monitrack/config/environment_store.dart';
import 'package:monitrack/utils/api_config.dart';

void main() {
  group('AppEnvironment', () {
    test('URL HTTPS pour chaque environnement', () {
      expect(AppEnvironment.production.apiBaseUrl,
          'https://fimus.honowa.com/api');
      expect(AppEnvironment.preproduction.apiBaseUrl,
          'https://prefimus.honowa.com/api');
      for (final env in AppEnvironment.values) {
        expect(env.apiBaseUrl, startsWith('https://'));
      }
      expect(AppEnvironment.production.host, 'fimus.honowa.com');
      expect(AppEnvironment.preproduction.host, 'prefimus.honowa.com');
    });

    test('clés de stockage et bases identiques aux noms historiques', () {
      const preprod = AppEnvironment.preproduction;
      expect(preprod.scoped('auth_token'), 'auth_token_dev');
      expect(preprod.scoped('db_legacy_owner'), 'db_legacy_owner_dev');
      expect(AppEnvironment.production.scoped('auth_token'), 'auth_token');
      expect(preprod.sharedDbName, 'monitrack_dev.db');
      expect(preprod.dbPrefix, 'monitrack_dev_');
      expect(AppEnvironment.production.sharedDbName, 'monitrack.db');
    });

    test('identité persistée', () {
      expect(AppEnvironment.tryParse('prod'), AppEnvironment.production);
      expect(AppEnvironment.tryParse('preprod'), AppEnvironment.preproduction);
      expect(AppEnvironment.tryParse('dev|http://x'), isNull);
      expect(AppEnvironment.tryParse(null), isNull);
    });
  });

  group('EnvironmentStore.load', () {
    const launchPreprod = AppEnvironment.preproduction;

    test("l'origine web impose l'environnement, hôte exact seulement", () {
      expect(EnvironmentStore.forOrigin(Uri.parse('https://fimus.honowa.com/app/')),
          AppEnvironment.production);
      expect(
          EnvironmentStore.forOrigin(
              Uri.parse('https://PREFIMUS.honowa.com/app/#/login')),
          AppEnvironment.preproduction);
      // `flutter run -d chrome` et tout hôte inconnu : pas de verrou.
      expect(EnvironmentStore.forOrigin(Uri.parse('http://localhost:5000/')),
          isNull);
      expect(EnvironmentStore.forOrigin(Uri.parse('https://autre.honowa.com/')),
          isNull);
      expect(
          EnvironmentStore.forOrigin(
              Uri.parse('https://fimus.honowa.com.evil.example/')),
          isNull);
      // Hors web, aucune origine ne verrouille (les tests tournent en VM).
      expect(EnvironmentStore.lockedByOrigin, isNull);
    });

    test('sans choix enregistré : profil de lancement', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      expect(EnvironmentStore.load(prefs, launch: launchPreprod), launchPreprod);
      expect(EnvironmentStore.load(prefs, launch: AppEnvironment.production),
          AppEnvironment.production);
      expect(EnvironmentStore.load(null, launch: AppEnvironment.production),
          AppEnvironment.production);
    });

    test('le choix enregistré vaut pour le même profil de lancement', () async {
      SharedPreferences.setMockInitialValues({});
      await EnvironmentStore.save(AppEnvironment.preproduction,
          launch: AppEnvironment.production);
      final prefs = await SharedPreferences.getInstance();
      expect(EnvironmentStore.load(prefs, launch: AppEnvironment.production),
          AppEnvironment.preproduction);
    });

    test("un nouveau profil de lancement écarte l'ancien choix", () async {
      SharedPreferences.setMockInitialValues({});
      await EnvironmentStore.save(AppEnvironment.production,
          launch: AppEnvironment.production);
      final prefs = await SharedPreferences.getInstance();
      expect(EnvironmentStore.load(prefs, launch: launchPreprod), launchPreprod);
    });

    test("l'ancien mode dev (serveur local) est ignoré puis purgé", () async {
      SharedPreferences.setMockInitialValues({
        'app_config_is_dev_mode': true,
        'app_config_dev_host_type': 'emulator',
        'app_config_custom_dev_url': 'http://192.168.1.50:8000/api',
      });
      final prefs = await SharedPreferences.getInstance();
      expect(EnvironmentStore.load(prefs, launch: AppEnvironment.production),
          AppEnvironment.production);

      await EnvironmentStore.save(AppEnvironment.preproduction);
      expect(prefs.containsKey('app_config_is_dev_mode'), isFalse);
      expect(prefs.containsKey('app_config_dev_host_type'), isFalse);
      expect(prefs.containsKey('app_config_custom_dev_url'), isFalse);
      expect(prefs.getString('app_config_environment'), 'preprod');
    });

    test('reset : retour au profil de lancement', () async {
      SharedPreferences.setMockInitialValues({});
      await EnvironmentStore.save(AppEnvironment.preproduction);
      expect(await EnvironmentStore.reset(), EnvironmentStore.launchDefault);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.containsKey('app_config_environment'), isFalse);
    });
  });

  group('ApiConfig', () {
    tearDown(() => ApiConfig.configure(AppEnvironment.production));

    test("les endpoints suivent l'environnement actif", () {
      ApiConfig.configure(AppEnvironment.preproduction);
      expect(ApiConfig.isPreprod, isTrue);
      expect(ApiConfig.isProduction, isFalse);
      expect(ApiConfig.login, 'https://prefimus.honowa.com/api/login');
      expect(ApiConfig.storageUrl, 'https://prefimus.honowa.com/storage');

      ApiConfig.configure(AppEnvironment.production);
      expect(ApiConfig.isProduction, isTrue);
      expect(ApiConfig.login, 'https://fimus.honowa.com/api/login');
    });
  });
}
