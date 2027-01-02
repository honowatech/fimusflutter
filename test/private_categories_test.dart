import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:monitrack/providers/expense_provider.dart';
import 'package:monitrack/services/database_service.dart';
import 'package:monitrack/services/sync_service.dart';
import 'package:monitrack/utils/api_client.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'sync_fake_dio.dart';

/// Catégories personnelles : celles des autres utilisateurs, reçues du temps
/// du pool commun, disparaissent ; une suppression part au serveur.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const fichier = 'private_categories.db';
  late Database db;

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
    SyncService().resetPushLock();
  });

  tearDown(() async {
    ApiClient.debugReset();
    SyncService().resetPushLock();
    await DatabaseService.instance.close();
  });

  Future<void> categorie(String nom, {int envoyee = 1}) =>
      db.insert('categories', {
        'id': 'cat-$nom',
        'name': nom,
        'type': 'expense',
        'is_synced': envoyee,
        'sync_action': envoyee == 1 ? 'updated' : 'created',
        'updated_at': '2027-01-01T10:00:00.000',
      });

  Future<Set<String>> noms() async =>
      {for (final r in await db.query('categories')) r['name'] as String};

  Future<void> tirer(Object? categories) {
    ApiClient.debugOverride(dioFeint((options) =>
        reponseJson(options, <String, dynamic>{'categories': categories})));
    return SyncService().pull();
  }

  test('seules les catégories inutilisées des autres sont retirées', () async {
    await categorie('Autre');
    await categorie('Etrangere');
    await categorie('Servie');
    await categorie('En Attente', envoyee: 0);
    await db.insert(
        'expenses', {...depenseLocale('dep', isSynced: 1), 'category': 'Servie'});

    await tirer([
      {'uuid': 'srv-autre', 'name': 'Autre', 'type': 'expense'},
    ]);

    expect(await noms(), {'Autre', 'Servie', 'En Attente'});
  });

  test('une réponse sans catégorie ne retire rien', () async {
    await categorie('Moto');
    await tirer(null);
    await tirer(<dynamic>[]);
    expect(await noms(), {'Moto'});
  });

  test('supprimer une catégorie envoie sa suppression, puis l’efface',
      () async {
    await categorie('Moto');
    await categorie('Autre');
    final envois = <List<dynamic>>[];
    ApiClient.debugOverride(dioFeint((options) {
      if (options.path.contains('push')) {
        envois.add((options.data as Map)['categories'] as List);
      }
      return reponseJson(options, {'message': 'ok'});
    }));
    final provider = ExpenseProvider();
    await provider.loadData();

    await provider.deleteCategory('Moto');
    expect(provider.categories, isNot(contains('Moto')));
    await SyncService().push();

    final envoi = envois.expand((e) => e).single as Map;
    expect(envoi['name'], 'Moto');
    expect(envoi['sync_action'], 'deleted');
    expect(await noms(), {'Autre'});
  });

  test('une catégorie supprimée hors ligne puis recréée reste proposée',
      () async {
    await categorie('Moto');
    ApiClient.debugOverride(dioFeint((options) => throw panneReseau(options)));
    final provider = ExpenseProvider();
    await provider.loadData();

    await provider.deleteCategory('Moto');
    await provider.addCategory('Moto');
    await provider.loadData();

    expect(provider.categories.where((c) => c == 'Moto'), hasLength(1));
  });
}
