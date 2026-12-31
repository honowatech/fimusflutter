import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:monitrack/services/database_service.dart';
import 'package:monitrack/services/sync_service.dart';
import 'package:monitrack/utils/api_client.dart';

import 'sync_fake_dio.dart';

/// Lien opération → compte à travers la synchronisation (anomalie B1), et
/// devise des produits, que le serveur ne connaît pas (anomalie M6).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const fichier = 'sync_expense_account_link.db';
  const compte = '0b6b6a1e-6d2a-4a39-9a55-0d1f5a5f7c10';
  late Database db;
  late SyncService sync;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await DatabaseService.instance.close();
    final f = File(p.join(await getDatabasesPath(), fichier));
    if (f.existsSync()) f.deleteSync();
    await DatabaseService.instance.switchDatabase(name: fichier);
    db = await DatabaseService.instance.database;
    sync = SyncService()
      ..resetPushLock()
      ..clearConflicts();
  });

  tearDown(() async {
    ApiClient.debugReset();
    sync.resetPushLock();
    await DatabaseService.instance.close();
  });

  Future<Object?> compteApresPull(Map<String, dynamic> cles) async {
    ApiClient.debugOverride(dioFeint((o) => reponseJson(o, {
          'expenses': [
            {
              'uuid': 'dep-1',
              'title': 'Test lien compte',
              'amount': '1500.00',
              'type': 'expense',
              'date': '2026-12-22T00:40:00',
              ...cles,
            },
          ],
        })));
    expect((await sync.pull()).success, isTrue);
    return (await db.query('expenses')).single['accountId'];
  }

  test('réponse observée : account_uuid nul, uuid du compte dans account_id',
      () async {
    await db.insert('expenses', {
      ...depenseLocale('dep-1', isSynced: 1, syncAction: 'updated'),
      'accountId': compte,
    });
    expect(
        await compteApresPull({'account_id': compte, 'account_uuid': null}),
        compte);
  });

  test('account_uuid renseigné l’emporte, accountId reste accepté', () async {
    expect(
        await compteApresPull({'account_id': 'autre', 'account_uuid': compte}),
        compte);
    expect(await compteApresPull({'accountId': compte}), compte);
  });

  test('opération sans compte : le lien reste nul', () async {
    expect(await compteApresPull({'account_id': null, 'account_uuid': null}),
        isNull);
  });

  test('push : le lien part sous accountId, la clé lue par le serveur',
      () async {
    await db.insert(
        'expenses', {...depenseLocale('dep-1'), 'accountId': compte});
    Map<String, dynamic>? envoye;
    ApiClient.debugOverride(dioFeint((o) {
      envoye = Map<String, dynamic>.from(o.data as Map);
      return reponseJson(o, {'message': 'Sync successful'});
    }));

    expect((await sync.push()).success, isTrue);
    expect((envoye!['expenses'] as List).single['accountId'], compte);
  });

  test('produit : un pull sans devise n’efface pas la devise locale',
      () async {
    await db.insert('products', {
      'id': 'prod-1',
      'name': 'Pagne',
      'price': 19000.0,
      'currency': 'XAF',
      'is_synced': 1,
      'sync_action': 'updated',
    });
    ApiClient.debugOverride(dioFeint((o) => reponseJson(o, {
          'products': [
            {'uuid': 'prod-1', 'name': 'Pagne', 'price': '19500.00'},
          ],
        })));

    expect((await sync.pull()).success, isTrue);
    final ligne = (await db.query('products')).single;
    expect(ligne['price'], 19500.0);
    expect(ligne['currency'], 'XAF');
  });
}
