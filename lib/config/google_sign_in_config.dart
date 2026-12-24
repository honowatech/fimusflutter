import 'package:flutter/foundation.dart' show kIsWeb;

/// Identifiants OAuth de la connexion Google, par plateforme.
///
/// - Android : identifiant lu par Google Play Services depuis
///   `google-services.json`, rien à passer ;
/// - iOS : [iosClientId] ;
/// - serveur : [serverClientId], audience du jeton vérifiée par l'API
///   (`GOOGLE_CLIENT_IDS` côté Laravel) ;
/// - web : [webClientId], un identifiant de type « Application Web » dont les
///   origines autorisées sont `https://fimus.honowa.com` et
///   `https://prefimus.honowa.com`. Fourni au build par
///   `--dart-define=FIMUS_GOOGLE_WEB_CLIENT_ID=…` et **à ajouter aussi à
///   `GOOGLE_CLIENT_IDS`** sur les deux serveurs, sinon l'API refusera le
///   jeton. Tant qu'il n'est pas fourni, le bouton Google est masqué sur web
///   (docs/plan-compatibilite-web.md §3.5).
///
/// Ces identifiants sont publics par nature (ils voyagent dans le binaire et
/// dans la page) : ce ne sont pas des secrets.
class GoogleSignInConfig {
  GoogleSignInConfig._();

  static const String iosClientId =
      '60857387958-c37ds66bcu99ejio7gp801lcomg4b38j.apps.googleusercontent.com';

  static const String serverClientId =
      '60857387958-er15r76tt09pkco2fo5i3q6ti1c6pp9q.apps.googleusercontent.com';

  static const String webClientId =
      String.fromEnvironment('FIMUS_GOOGLE_WEB_CLIENT_ID');

  /// Vrai quand la connexion Google peut être proposée sur la plateforme
  /// courante : toujours sur mobile, sur web seulement avec un identifiant.
  static bool get isAvailable => !kIsWeb || webClientId.isNotEmpty;
}
