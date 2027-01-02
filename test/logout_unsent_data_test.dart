import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:monitrack/l10n/app_localizations_en.dart';
import 'package:monitrack/l10n/app_localizations_fr.dart';
import 'package:monitrack/providers/auth_provider.dart';
import 'package:monitrack/services/database_service.dart';
import 'package:monitrack/services/sync_service.dart';
import 'package:monitrack/utils/api_client.dart';
import 'package:monitrack/utils/api_config.dart';

import 'sync_fake_dio.dart';

/// Se déconnecter sans réseau effaçait la base locale, saisies non envoyées
/// comprises, alors que l'écran promet de préserver les données.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Database db;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      ApiConfig.env.scoped('auth_active_user_id'): '1',
      ApiConfig.env.scoped('auth_sessions'): jsonEncode([
        {'id': 1, 'name': 'Awa'},
      ]),
    });
    FlutterSecureStorage.setMockInitialValues({});
    SyncService().resetPushLock();
    await DatabaseService.instance.close();
    await DatabaseService.instance
        .switchDatabase(name: 'logout_unsent_data.db');
    await DatabaseService.instance.clearAllData();
    db = await DatabaseService.instance.database;
    await db.insert('expenses', depenseLocale('hors-ligne'));
  });

  tearDown(() async {
    ApiClient.debugReset();
    SyncService().resetPushLock();
    await DatabaseService.instance.close();
  });

  Future<int> deconnexion() async {
    final auth = AuthProvider()..debugSetUser({'id': 1, 'name': 'Awa'});
    await auth.logout();
    expect(auth.status, AuthStatus.unauthenticated);
    final base = await DatabaseService.instance.database;
    return (await base.query('expenses')).length;
  }

  test('hors connexion, les saisies non envoyées restent', () async {
    ApiClient.debugOverride(dioFeint((options) => throw panneReseau(options)));
    expect(await deconnexion(), 1);
  });

  test('tout est envoyé : la base du compte est purgée', () async {
    ApiClient.debugOverride(
        dioFeint((options) => reponseJson(options, {'message': 'ok'})));
    expect(await deconnexion(), 0);
  });

  test('le message de déconnexion annonce ces deux comportements', () {
    final fr = AppLocalizationsFr().logoutConfirmBody;
    expect(fr, contains('effacées de ce téléphone'));
    expect(fr, contains('pas encore envoyées restent'));
    final en = AppLocalizationsEn().logoutConfirmBody;
    expect(en, contains('removed from this phone'));
    expect(en, contains('not sent yet stay'));
  });
}
