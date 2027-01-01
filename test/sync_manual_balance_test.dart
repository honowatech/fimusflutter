import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:monitrack/models/account.dart';
import 'package:monitrack/providers/account_provider.dart';
import 'package:monitrack/services/database_service.dart';
import 'package:monitrack/services/sync_service.dart';
import 'package:monitrack/utils/api_client.dart';
import 'package:monitrack/utils/api_config.dart';

import 'sync_fake_dio.dart';

/// Recette générale de janvier 2027 : solde corrigé à la main et compte dont
/// le partage a été retiré.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const fichier = 'sync_manual_balance.db';
  late Database db;
  late SyncService sync;
  late List<Map<String, dynamic>> envois;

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
    await DatabaseService.instance.close();
    final f = File(p.join(await getDatabasesPath(), fichier));
    if (f.existsSync()) f.deleteSync();
    await DatabaseService.instance.switchDatabase(name: fichier);
    db = await DatabaseService.instance.database;
    envois = [];
    sync = SyncService();
    sync.resetPushLock();
    sync.clearConflicts();
  });

  tearDown(() async {
    ApiClient.debugReset();
    sync.resetPushLock();
    await DatabaseService.instance.close();
  });

  void serveurRepond(Map<String, dynamic> corps) => ApiClient.debugOverride(
    dioFeint((options) {
      if (options.data is Map) {
        envois.add(Map<String, dynamic>.from(options.data as Map));
      }
      return reponseJson(options, corps);
    }),
  );

  test(
    'le solde corrigé à la main est signalé au serveur, une seule fois',
    () async {
      await db.insert(
        'accounts',
        compteLocal('caisse', isSynced: 1, syncAction: 'updated'),
      );
      serveurRepond({'message': 'Sync successful'});
      final comptes = AccountProvider();
      final compte = Account.fromDbMap((await db.query('accounts')).single);

      await comptes.updateAccount(
        compte.copyWith(balance: 250000),
        balanceCorrected: true,
      );
      await sync.push();

      final premier = (envois.first['accounts'] as List).single as Map;
      expect(premier['balance'], 250000);
      expect(premier['balance_corrected'], 1);
      expect((await db.query('accounts')).single['balance_corrected'], 0);

      // Un simple changement de nom n'impose pas le solde de l'appareil.
      envois.clear();
      await comptes.updateAccount(compte.copyWith(name: 'Caisse 2'));
      await sync.push();

      final second = (envois.first['accounts'] as List).single as Map;
      expect(second['balance_corrected'], 0);
    },
  );

  test(
    'un compte dont le partage est retiré disparaît avec ses opérations',
    () async {
      await db.insert('accounts', {
        ...compteLocal('a-moi', isSynced: 1, syncAction: 'updated'),
        'owner_id': 1,
      });
      await db.insert('accounts', {
        ...compteLocal('partage', isSynced: 1, syncAction: 'updated'),
        'owner_id': 2,
        'is_shared': 1,
      });
      for (final id in ['dep-autre', 'dep-moi']) {
        await db.insert('expenses', {
          ...depenseLocale(id, isSynced: 1, syncAction: 'updated'),
          'accountId': 'partage',
        });
      }

      serveurRepond({
        'accounts': [],
        'expenses': [
          {
            'uuid': 'dep-moi',
            'title': 'Dépense',
            'amount': 1000,
            'account_id': 'partage',
          },
        ],
      });
      final resultat = await sync.pull();

      expect(resultat.success, isTrue, reason: resultat.error);
      expect(
        (await db.query('accounts')).single['id'],
        'a-moi',
        reason: 'seuls les comptes d’autrui peuvent être retirés ainsi',
      );
      expect(
        (await db.query('expenses')).single['id'],
        'dep-moi',
        reason: 'mes propres opérations me sont toujours renvoyées',
      );
    },
  );
}
