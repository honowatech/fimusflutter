/// Retrait de l'écran d'attente HTML de `web/index.html`.
///
/// L'écran d'attente reste affiché par-dessus Flutter jusqu'à ce que le
/// premier vrai écran (connexion, accueil…) soit prêt : sans cela, on verrait
/// entre les deux l'écran d'attente Flutter redessiner le logo, le temps de
/// décoder l'image. Sur mobile, ne fait rien.
///
/// Import conditionnel : `dart:js_interop` n'existe que sur le web.
library;

export 'web_loader_stub.dart' if (dart.library.js_interop) 'web_loader_web.dart';
