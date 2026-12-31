import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:shared_preferences/shared_preferences.dart';
import 'app_environment.dart';

/// Chargement et persistance de l'environnement.
///
/// Priorité :
/// 0. sur web, l'origine de la page quand elle est l'un des deux serveurs
///    ([forOrigin]) : l'application servie par `prefimus.honowa.com/app`
///    parle à la préprod, celle de `fimus.honowa.com/app` à la production,
///    et personne ne peut les croiser ;
/// 1. choix enregistré via le basculeur du profil (compte administrateur ou
///    debug), tant que le profil de lancement n'a pas changé depuis ;
/// 2. profil de lancement (`--dart-define=FIMUS_ENV=preprod`, cf.
///    `.vscode/launch.json`) ;
/// 3. production.
///
/// Les deux environnements étant des serveurs HTTPS, le choix est honoré
/// aussi en release : c'est ce qui permet à l'administrateur de basculer sur
/// la préprod depuis l'application publiée.
class EnvironmentStore {
  EnvironmentStore._();

  /// Environnement imposé par l'origine d'une page web, ou `null` si l'hôte
  /// n'est pas l'un des deux serveurs (`localhost` de `flutter run -d chrome`,
  /// où le profil de lancement et le basculeur gardent la main).
  ///
  /// Comparaison sur l'hôte exact : un sous-domaine inconnu ne doit pas être
  /// pris pour la production.
  static AppEnvironment? forOrigin(Uri origin) {
    final host = origin.host.toLowerCase();
    for (final env in AppEnvironment.values) {
      if (host == env.host) return env;
    }
    return null;
  }

  /// Environnement verrouillé par l'origine de la page (web servi par l'un
  /// des deux serveurs), sinon `null`.
  static AppEnvironment? get lockedByOrigin =>
      kIsWeb ? forOrigin(Uri.base) : null;

  static const _keyEnvironment = 'app_config_environment';
  static const _keyLaunchProfile = 'app_config_launch_profile';

  /// Clés de l'ancien basculeur « serveur local », purgées à la première
  /// écriture. Un mode dev enregistré pointait vers un serveur local qui
  /// n'existe plus : il est ignoré au chargement.
  static const _legacyKeys = [
    'app_config_is_dev_mode',
    'app_config_dev_host_type',
    'app_config_custom_dev_url',
    'app_config_isolate_database',
  ];

  static const _envDefine = String.fromEnvironment('FIMUS_ENV');

  /// Environnement imposé par les `--dart-define` du lancement.
  static AppEnvironment get launchDefault =>
      _envDefine == 'preprod' || _envDefine == 'local'
          ? AppEnvironment.preproduction
          : AppEnvironment.production;

  static AppEnvironment load(SharedPreferences? prefs, {AppEnvironment? launch}) {
    final locked = lockedByOrigin;
    if (locked != null) return locked;

    launch ??= launchDefault;
    final saved = AppEnvironment.tryParse(prefs?.getString(_keyEnvironment));
    if (saved == null) return launch;

    // Choix enregistré sous un autre profil de lancement : le nouveau profil
    // l'emporte.
    final savedLaunch =
        prefs!.getString(_keyLaunchProfile) ?? AppEnvironment.production.id;
    if (savedLaunch != launch.id) return launch;
    return saved;
  }

  static Future<void> save(AppEnvironment env, {AppEnvironment? launch}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyEnvironment, env.id);
    await prefs.setString(_keyLaunchProfile, (launch ?? launchDefault).id);
    for (final key in _legacyKeys) {
      await prefs.remove(key);
    }
  }

  /// Efface le choix et retourne le profil de lancement.
  static Future<AppEnvironment> reset() async {
    final prefs = await SharedPreferences.getInstance();
    for (final key in [_keyEnvironment, _keyLaunchProfile, ..._legacyKeys]) {
      await prefs.remove(key);
    }
    return launchDefault;
  }
}
