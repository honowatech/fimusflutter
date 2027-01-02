import 'package:flutter_test/flutter_test.dart';
import 'package:monitrack/services/database_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Plusieurs appels simultanés ouvraient chacun la base : sur un appareil, la
/// migration vers le chiffrement se faisait deux fois en même temps.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  var ouvertures = 0;

  setUp(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    await DatabaseService.instance.switchDatabase(name: 'course_ouverture.db');
    await DatabaseService.instance.close();
    ouvertures = 0;
    DatabaseService.debugAvantOuverture = () async {
      ouvertures++;
      await Future<void>.delayed(const Duration(milliseconds: 20));
    };
  });

  tearDown(() async {
    DatabaseService.debugAvantOuverture = null;
    await DatabaseService.instance.close();
  });

  test('dix demandes simultanées n’ouvrent la base qu’une fois', () async {
    final bases = await Future.wait(
        [for (var i = 0; i < 10; i++) DatabaseService.instance.database]);
    expect(ouvertures, 1);
    expect(bases.toSet(), hasLength(1));
    expect(bases.first.isOpen, isTrue);
  });

  test('une bascule demandée pendant l’ouverture passe après elle', () async {
    final avant = DatabaseService.instance.database;
    final bascule =
        DatabaseService.instance.switchDatabase(name: 'course_bascule.db');
    final pendant = DatabaseService.instance.database;
    await Future.wait([avant, bascule, pendant]);

    final active = await DatabaseService.instance.database;
    expect(ouvertures, 2);
    expect(active.isOpen, isTrue);
    expect(active.path, endsWith('course_bascule.db'));
  });

  test('une ouverture en échec ne bloque pas les suivantes', () async {
    DatabaseService.debugAvantOuverture = () => throw StateError('disque');
    await expectLater(DatabaseService.instance.database, throwsStateError);
    DatabaseService.debugAvantOuverture = null;
    expect((await DatabaseService.instance.database).isOpen, isTrue);
  });
}
