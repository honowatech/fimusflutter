/// Environnement d'exécution : source de vérité unique pour l'URL de l'API,
/// les clés de stockage et les noms de bases.
///
/// Deux environnements seulement, tous deux hébergés en HTTPS :
/// - [production] : `fimus.honowa.com`, celui des utilisateurs Play Store ;
/// - [preproduction] : `prefimus.honowa.com`, pour valider une version avant
///   publication. Réservé au compte administrateur (et au debug).
///
/// Le serveur local (fimus.local, 10.0.2.2…) a été abandonné : la préprod
/// hérite de ses clés de stockage (`*_dev`) et de ses bases
/// (`monitrack_dev*`) afin de rester isolée de la production sans migration.
enum AppEnvironment {
  production('https://fimus.honowa.com/api', 'prod'),
  preproduction('https://prefimus.honowa.com/api', 'preprod');

  const AppEnvironment(this.apiBaseUrl, this.id);

  static const String prodBaseUrl = 'https://fimus.honowa.com/api';
  static const String preprodBaseUrl = 'https://prefimus.honowa.com/api';

  /// URL de base de l'API (toujours HTTPS).
  final String apiBaseUrl;

  /// Identité stable, persistée et utilisée comme clé de redémarrage.
  final String id;

  bool get isPreprod => this == preproduction;
  bool get isProduction => this == production;

  /// Hôte affiché à l'utilisateur (`fimus.honowa.com`).
  String get host => Uri.parse(apiBaseUrl).host;

  static AppEnvironment? tryParse(String? id) {
    for (final env in values) {
      if (env.id == id) return env;
    }
    return null;
  }

  /// Clé de stockage propre à l'environnement : `auth_token` en production,
  /// `auth_token_dev` en préprod (noms historiques conservés, aucune migration).
  String scoped(String key) => isPreprod ? '${key}_dev' : key;

  /// Préfixe des bases SQLite par compte.
  String get dbPrefix => isPreprod ? 'monitrack_dev_' : 'monitrack_';

  /// Base partagée historique (sans session active).
  String get sharedDbName => isPreprod ? 'monitrack_dev.db' : 'monitrack.db';

  @override
  String toString() => 'AppEnvironment($id)';
}
