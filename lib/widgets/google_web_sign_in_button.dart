/// Bouton « Se connecter avec Google » rendu par le SDK Google Identity
/// Services, seule voie de connexion interactive sur web
/// (`GoogleSignIn.authenticate()` y lève « not supported on the web »).
///
/// Import conditionnel : `package:google_sign_in_web/web_only.dart` ne compile
/// que pour le web. Sur mobile, le widget rend un `SizedBox.shrink()` et n'est
/// de toute façon jamais monté (voir `LoginScreen`).
export 'google_web_sign_in_button_stub.dart'
    if (dart.library.js_interop) 'google_web_sign_in_button_web.dart';
