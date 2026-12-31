/// Implémentation web de la copie de base héritée (voir `legacy_db_copy.dart`).
///
/// Sur web, les bases vivent dans IndexedDB, sans système de fichiers : il n'y
/// a jamais eu de base partagée pré-multicompte à reprendre. Non-opération.
Future<void> copyLegacyDbFileIfNeeded(
    List<String> legacyNames, String targetName) async {}
