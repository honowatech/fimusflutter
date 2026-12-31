import 'dart:io';

import 'package:path/path.dart' show join;
import 'package:sqflite/sqflite.dart' show getDatabasesPath;

/// Implémentation mobile/desktop de la copie de base héritée (voir
/// `legacy_db_copy.dart`). Seule bibliothèque de `DatabaseService` autorisée à
/// importer `dart:io` : le reste du service doit rester compilable et
/// exécutable sur web.
Future<void> copyLegacyDbFileIfNeeded(
    List<String> legacyNames, String targetName) async {
  try {
    final dir = await getDatabasesPath();
    final target = File(join(dir, targetName));
    if (await target.exists()) return;
    for (final name in legacyNames) {
      if (name == targetName) continue;
      final legacy = File(join(dir, name));
      if (await legacy.exists()) {
        await legacy.copy(target.path);
        return;
      }
    }
  } catch (_) {
    // Migration best-effort : en cas d'échec, la base du compte démarre
    // vide et se repeuple depuis le serveur à la première synchronisation.
  }
}
