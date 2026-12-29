import 'dart:js_interop';
import 'dart:js_interop_unsafe';

/// Web : appelle `window.fimusHideLoader()`, défini dans `web/index.html`.
/// Sans effet s'il a déjà été retiré ou si la page hôte ne le définit pas.
void dismissWebLoader() {
  try {
    if (globalContext.has('fimusHideLoader')) {
      globalContext.callMethod('fimusHideLoader'.toJS);
    }
  } catch (_) {
    // L'écran d'attente se retire de toute façon seul (délai de secours).
  }
}
