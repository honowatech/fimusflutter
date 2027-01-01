# Fimus — plan de compatibilité web (build servi sous `/app`)

Rédigé le **5 novembre 2026**, à partir de l'état du dépôt (commit `6154d1a`) et d'un `flutter build web`
d'essai. Objectif : rendre l'application Flutter utilisable dans un navigateur et la servir depuis le
backend Laravel, à l'adresse `https://fimus.honowa.com/app` (et `https://prefimus.honowa.com/app` en
préproduction).

---

## 0. État des lieux

### Ce qui existe déjà
- `web/` est présent : `index.html` et `manifest.json` d'origine (nom « MoniTrack », description
  « A new Flutter project », couleur `#0175C2`), icônes par défaut, plus `sqflite_sw.js` et
  `sqlite3.wasm` (ajoutés le 17 août) pour SQLite en WebAssembly.
- `DatabaseService` possède déjà une branche `kIsWeb` qui ouvre la base par `sqflite_common_ffi_web`
  (SQLite dans IndexedDB). Le schéma (v19) est partagé avec le mobile.
- Le chiffrement SQLCipher est explicitement désactivé sur web (`ChiffrementBase.actif` ⇒ `!kIsWeb`),
  `docs/chiffrement-base-locale.md` §4 l'assume.
- `main.dart` protège déjà le splash natif, le handler FCM d'arrière-plan et le retrait du splash par
  `kIsWeb` ; `AppUpdateService.isSupported`, `BatteryOptimizationBanner`, `supportsExactAlarms` et
  `AuthService.deviceModel` ont leur repli web.
- Côté backend, `config/cors.php` autorise toutes les origines sur `api/*`, et l'authentification est
  par jeton Sanctum (Bearer) : aucune session cookie à gérer. `GOOGLE_CLIENT_IDS` accepte plusieurs
  identifiants OAuth, séparés par des virgules.
- La compilation web : voir §0.3 (résultat du build d'essai).

### Ce qui bloque ou dégrade à l'exécution (pas à la compilation)
Flutter web tolère `import 'dart:io'`, mais toute **méthode de plugin sans implémentation web** lève
`MissingPluginException` au moment de l'appel. Inventaire, classé par impact produit :

| Capacité | Plugin | Web ? | Conséquence sur web | Décision proposée |
|---|---|---|---|---|
| Composer un code USSD (`*126#`) | canal natif `com.honowa.fimus/ussd` + `flutter_phone_direct_caller` | non | cœur du produit mobile, impossible dans un navigateur | **Mode consultation** : afficher le code, bouton « Copier », lien `tel:` (ouvre le composeur sur un téléphone) |
| Choisir un contact | `flutter_native_contact_picker` (fork local, Android seul) | non | bouton « contact » inopérant | Masquer le bouton, saisie manuelle |
| Détection root | `safe_device` (fork local) | non | appel levant, déjà absorbé par `catchError` | Ne pas appeler sur web |
| Biométrie | `local_auth` | non | `isDeviceSupported` lève, absorbé → `false` | Masquer l'interrupteur ; le verrou PIN reste |
| Notifications locales / rappels | `flutter_local_notifications`, `flutter_timezone` | non | `initialize` lève ; rappels de dette non planifiés | Désactiver la planification locale sur web ; garder les préférences serveur |
| Push FCM | `firebase_core`, `firebase_messaging` | oui, mais non configuré (`Firebase.initializeApp()` sans `firebase_options.dart`, pas de `firebase-messaging-sw.js`) | init échoue dans les 2 s, `_firebaseReady=false` | **Hors périmètre v1** ; la boîte de réception (`inbox_repository`, API) reste lisible |
| Mise à jour forcée Play | `in_app_update` | non | déjà court-circuité (`isSupported`) | Rien |
| Permissions | `permission_handler` | partiel (`permission_handler_html`) | `Permission.phone` → refusé | Ne pas demander sur web |
| Connexion Google | `google_sign_in` 7.x | oui, **API différente** | `authenticate()` lève « not supported on the web », `serverClientId` interdit (assert) | `renderButton()` de `google_sign_in_web`, identifiant client **Web** à créer et à ajouter à `GOOGLE_CLIENT_IDS` |
| Photo produit | `image_picker` + `dart:io File` | picker oui, `File()`/`Image.file` non | `products_screen.dart:201`, `add_product_screen.dart:211` cassent | Passer par `XFile.readAsBytes()` + `Image.memory`, ou téléverser vers l'API (voir §3.4) |
| Scan QR | `mobile_scanner` 7 | oui (caméra, HTTPS requis) | fonctionne | Recette |
| Stockage sécurisé | `flutter_secure_storage` | oui (WebCrypto sur `localStorage`) | jeton, PIN et sel stockés chiffrés mais **sur la machine de l'utilisateur** | Accepté (standard pour une SPA), voir §6 |
| Base locale | `sqflite_common_ffi_web` | oui | base en **clair** dans IndexedDB | Accepté pour v1, documenté |
| Réseau, préférences, polices, graphiques, liens | `dio`, `http`, `connectivity_plus`, `shared_preferences`, `google_fonts`, `fl_chart`, `url_launcher`, `device_info_plus` | oui | — | Rien (CSP à prévoir pour `fonts.gstatic.com`, §4.3) |

### 0.3 Résultat du build d'essai
`flutter build web --release --base-href /app/` **compile sans modification** (226 s). Détail et
tailles en fin de document.

---

## 1. Décisions de cadrage (à valider avant de coder)

1. **Périmètre fonctionnel web v1 = « consultation et saisie »** : tout ce que fait l'app mobile sauf la
   composition USSD, le sélecteur de contacts, la biométrie, les rappels locaux et les pushs. Les
   données restent synchronisées avec les mêmes `sync/push` et `sync/pull`.
2. **Même origine que l'API** : l'app web est servie par le backend Laravel lui-même, sous
   `public/app/`. Sur web, l'environnement n'est plus choisi par l'utilisateur : il est **déduit de
   l'origine** (`fimus.honowa.com/app` → prod, `prefimus.honowa.com/app` → préprod). Plus de CORS, et
   impossible de pointer la préprod sur la base de prod.
3. **Stratégie d'URL en `#`** (défaut Flutter) : `https://fimus.honowa.com/app/#/...`. Aucune route
   Laravel de repli n'est nécessaire ; un seul `index.html`. Passer en chemins propres (`/app/comptes`)
   est possible plus tard avec une route attrape-tout.
4. **Base locale en clair sur web** : assumé en v1. L'alternative (web « en ligne seulement », sans
   IndexedDB) supprimerait le mode hors ligne et demanderait de réécrire les providers : non retenu.
5. **Rendu** : `flutter build web --release` (JS, CanvasKit) avec `--no-web-resources-cdn` pour
   embarquer CanvasKit au lieu de le charger depuis `gstatic.com` (connexions limitées). Le mode
   `--wasm` est une optimisation ultérieure, à mesurer.
6. **Production déployée à la main** (cf. commentaire `fimus.honowa.com` dans `sites.yaml` de
   honowa-ops) : le plan vise d'abord la **préprod** par `/honowa-devops:deploy`, puis la prod sur accord.

---

## 2. Phase 1 — Un build qui démarre dans le navigateur (≈ 1 à 2 jours)

Objectif : `flutter run -d chrome` affiche l'écran de bienvenue, la connexion par e-mail fonctionne,
les données se synchronisent et persistent après rechargement.

**État au 6 novembre 2026 — réalisé** (dépôt Flutter, non commité) :
- `web/index.html` (titre FIMUS, `theme-color`, écran d'attente retiré au premier frame),
  `web/manifest.json`, icônes régénérées depuis `icon.png`, `sqflite_sw.js`/`sqlite3.wasm` régénérés
  à la version verrouillée (1.1.2) ;
- `lib/main.dart` : `safe_device` et Firebase ne sont plus appelés sur web, `NotificationService.init`
  sort immédiatement sur web (planificateur « non prêt » ⇒ rappels en non-opération) ;
  `syncFcmToken` et `NotificationPermissionService.requestPermission` ont un repli web ;
  `SecurityProvider` n'interroge plus `local_auth` sur web ;
- `DatabaseService` n'importe plus `dart:io` : la copie de base héritée est dans
  `lib/services/platform/legacy_db_copy*.dart` (import conditionnel, non-opération sur web) ;
- environnement verrouillé par l'origine : `EnvironmentStore.forOrigin` / `lockedByOrigin`,
  `AppConfigProvider.isLockedByOrigin`, carte « Environnement » en lecture seule, texte
  `environmentLockedByOrigin` (fr/en), test unitaire ajouté ;
- `.claude/launch.json` : configuration `fimus-web` (`flutter run -d web-server --web-port 5000`,
  profil préprod) pour l'aperçu dans le navigateur.

Vérifié dans Chrome (debug, `localhost:5000`, API préprod) : écran d'attente, bienvenue avec bannière
PRÉPROD, onboarding complet (langue, pays via l'API, notifications « non autorisées » sans plantage,
profil), écran de connexion, préférences conservées au rechargement. `flutter analyze` : 0 erreur (un
avertissement préexistant, `_sendSms` inutilisé dans `staff_screen.dart`) ; `flutter test` : 741/741.

Vérifié ensuite avec le compte administrateur de préprod (connexion saisie par l'utilisateur) :
profil affiché, « Synchroniser maintenant » → « 0 envoyés, 32 reçus », base IndexedDB
`sqflite_databases` créée (38 blocs), accueil retrouvé avec la session après rechargement complet de
la page, carte « Environnement » avec interrupteur et test de connexion réussi (≈ 2 s, sur
`localhost` l'origine ne verrouille pas), déconnexion → écran de connexion, données locales
conservées (comportement annoncé par le dialogue, identique au mobile).

Deux remarques :
- les images d'annonces (`/storage/announcements/…`) sont refusées par CORS depuis `localhost`, car
  `config/cors.php` ne couvre que `api/*`. Sans objet une fois l'app servie sous `/app` par le même
  hôte (même origine). Si un jour l'app web et l'API étaient sur des hôtes distincts, ajouter
  `storage/*` aux `paths` ;
- les drapeaux emoji de la liste des pays s'affichent en carrés sous Windows (police système sans
  glyphes de drapeaux), ce n'est pas propre à Fimus.

- **Coquille web** (`web/`)
  - `index.html` : titre « FIMUS », description, `theme-color`, écran d'attente HTML/CSS pendant le
    chargement du moteur (il n'y a pas de splash natif sur web : `flutter_native_splash` est à
    `web: false`), `<base href="$FLUTTER_BASE_HREF">` conservé (rempli par `--base-href /app/`).
  - `manifest.json` : nom « Fimus », `start_url` `.`, couleurs du thème, icônes régénérées par
    `flutter_launcher_icons` (section `web:` déjà présente dans `pubspec.yaml`) à partir de `icon.png`.
  - Régénérer `sqflite_sw.js` + `sqlite3.wasm` à la version verrouillée de `sqflite_common_ffi_web`
    (`dart run sqflite_common_ffi_web:setup --force`) : ceux du 17 août datent d'une version antérieure.
- **Démarrage (`lib/main.dart`)**
  - Ne pas appeler `SafeDevice.isJailBroken` ni `Firebase.initializeApp()` sur web (aujourd'hui ils
    échouent puis sont absorbés : 2 s perdues au lancement).
  - `NotificationService().init()` : sortir immédiatement sur web (pas de timezone, pas de plugin local,
    pas de FCM) tout en laissant la boîte de réception serveur fonctionner.
  - `SecurityProvider` : ne pas interroger `local_auth` sur web.
- **Base locale** (`lib/services/database_service.dart`)
  - Isoler `dart:io` derrière un import conditionnel (`if (dart.library.js_interop)`) ou un petit
    fichier `database_platform_io.dart` / `database_platform_web.dart`, pour que la branche web ne
    dépende plus de la tolérance du compilateur (point 5.2 de `docs/reste-a-faire.md`).
  - Vérifier `switchToUserDatabase` (multicompte) et `deleteDatabase` sur IndexedDB.
- **Environnement** (`lib/config/environment_store.dart`, `AppConfigProvider`)
  - Sur web, `EnvironmentStore.load` rend l'environnement déduit de `Uri.base.host` et ignore la
    préférence enregistrée ; la carte « Environnement » du profil devient en lecture seule.

Livrable : l'app tourne en local (`flutter run -d chrome --web-port 5000`) contre la préprod.

---

## 3. Phase 2 — Abstraction des capacités et adaptations d'écrans (≈ 2 à 3 jours)

Introduire un objet unique **`PlatformCapabilities`** (`lib/config/platform_capabilities.dart`), fourni
par Provider, avec des booléens : `canDialUssd`, `canPickContact`, `canUseBiometrics`,
`canScheduleLocalReminders`, `canReceivePush`, `supportsInAppUpdate`, `hasFileSystem`. Une seule
source de vérité, injectable dans les tests (on ne peut pas basculer `kIsWeb` sous `flutter test`).

> **Décision du 1er janvier 2027** : le mode consultation ci-dessous est abandonné, l'USSD ne pouvant pas
> fonctionner dans un navigateur. Sans `canDialUssd`, tout le module est absent du web : onglet,
> raccourci d'accueil, opérateurs du profil, historique et textes. `UssdProvider(enabled: false)` ne
> lit ni ne modifie les données USSD, qui restent synchronisées pour le mobile.

- **3.1 USSD — mode consultation** (`operation_screen.dart:288`, `ussd_screen.dart:853`,
  `history_screen.dart:232`, `lib/services/ussd_service.dart`)
  - `UssdService.executeUssd` : sur web, copier le code final dans le presse-papiers et ouvrir
    `tel:<code encodé>` (`url_launcher`), qui pré-remplit le composeur sur un téléphone ; sur ordinateur,
    afficher le code dans une feuille « Composez ce code sur votre téléphone ».
  - Supprimer la demande `Permission.phone` sur web.
  - Textes à ajouter dans `app_fr.arb` / `app_en.arb` (parité obligatoire, puis `flutter gen-l10n`).
- **3.2 Contacts** (`operation_screen.dart:185`) : bouton masqué si `!canPickContact`.
- **3.3 Sécurité** (`security_provider.dart`, écran profil) : interrupteur biométrie masqué ; le verrou
  PIN et le verrouillage après 15 s en arrière-plan sont conservés (sur web, `AppLifecycleState.hidden`
  est émis quand l'onglet est masqué — à vérifier en recette).
- **3.4 Photos produit** (`add_product_screen.dart`, `products_screen.dart`, `models/product.dart`)
  - Sur web, un chemin de fichier n'existe pas : `photoPath` reçoit l'URL blob ou, mieux, la photo est
    **téléversée** vers l'API et `photo_url` est utilisé partout (le modèle lit déjà `photoUrl`/`photo_url`).
  - Affichage : `Image.network` si l'URL est `http(s)`/`blob:`, `Image.file` sinon, via un widget
    `ProductPhoto` unique. Retirer `dart:io` des deux écrans.
- **3.5 Connexion Google** (`login_screen.dart:460`)
  - Sur web : `GoogleSignIn.instance.initialize(clientId: <ID client Web>)` sans `serverClientId`, puis
    afficher `GoogleSignInPlatform.instance.renderButton()` à la place du bouton actuel, écouter
    `authenticationEvents` pour récupérer l'`idToken` et appeler `/auth/google` comme aujourd'hui.
  - **Action manuelle** : créer un identifiant OAuth « Application Web » dans la console Google Cloud
    (origines autorisées `https://fimus.honowa.com` et `https://prefimus.honowa.com`), puis l'ajouter à
    `GOOGLE_CLIENT_IDS` dans le `.env` des deux serveurs.
- **3.6 Notifications** (`notification_settings_screen.dart`, `notifications_screen.dart`)
  - Les préférences serveur restent modifiables ; les réglages purement locaux (heure de rappel locale,
    alarmes exactes, optimisation batterie) sont masqués si `!canScheduleLocalReminders`.
- **3.7 Mise à jour forcée** : `ForceUpdateGate` déjà neutre sur web. Prévoir à la place un
  rechargement automatique quand `version.json` du build change (voir §5.3).

Livrable : aucun `dart:io`, aucun appel de plugin natif non gardé dans `lib/` hors fichiers `_io.dart` ;
`flutter analyze` à 0 erreur/0 avertissement ; tests existants verts (564).

**État au 8 novembre 2026 — réalisé** (dépôt Flutter) :
- `lib/config/platform_capabilities.dart` : objet `PlatformCapabilities` (`native` / `web`), fourni par
  Provider dans `main.dart`, lu par `PlatformCapabilities.of(context)` avec repli sur la plateforme
  courante hors Provider (tests) ;
- USSD (§3.1) : `UssdService.executeUssd` rend un `UssdExecution` ; sur web il copie le code et tente
  `tel:` (`#` encodé), sans demander `Permission.phone`, et les trois écrans appelants affichent
  « Code … copié. Composez-le sur votre téléphone. » ; `dart:io` retiré du service ;
- contacts (§3.2) : bouton du carnet d'adresses masqué si `!canPickContact` (deux champs de
  `operation_screen.dart`) ;
- biométrie (§3.3) : rien à faire, `SecurityProvider` n'interroge plus `local_auth` sur web (phase 1) et
  l'interrupteur dépend déjà de `isBiometricsAvailable` ;
- photos (§3.4) : widget `ProductPhoto` + `lib/services/platform/local_image*.dart` (import
  conditionnel) ; `dart:io` retiré des deux écrans produit ; sur web la tuile ne sert qu'à montrer une
  photo déjà en ligne (`photo_url`) et le sélecteur est masqué (la colonne synchronisée `photo_path`
  est limitée à 255 caractères, une image encodée n'y tient pas — le téléversement vers l'API reste
  une évolution à part, utile aussi au mobile) ;
- Google (§3.5) : `lib/config/google_sign_in_config.dart` regroupe les identifiants ; sur web, bouton
  Google Identity Services (`lib/widgets/google_web_sign_in_button*.dart`, import conditionnel de
  `google_sign_in_web/web_only.dart`, dépendance déclarée) et connexion par
  `authenticationEvents` ; `LoginScreen` scindé en `_loginWithGoogle` (mobile) et
  `_completeGoogleLogin` (commun). **Tant que `--dart-define=FIMUS_GOOGLE_WEB_CLIENT_ID` n'est pas
  fourni au build, la section Google (séparateur compris) est masquée sur web.** Reste à faire côté
  console Google Cloud et serveurs (voir « Actions manuelles » ci-dessous) ;
- notifications (§3.6) : sur web, la carte de permission est remplacée par une carte d'information et la
  carte des alertes locales (budget, solde bas) est masquée ; les préférences serveur et l'heure de rappel
  restent modifiables ;
- tests : `test/platform_capabilities_test.dart` (capacités, `of()`, `ProductPhoto.imageProvider`).
  `flutter analyze` : 0 erreur, 1 avertissement préexistant ; `flutter test` : 746/746.

**Actions manuelles pour la connexion Google sur web** :
1. Console Google Cloud, projet `60857387958` : créer un identifiant OAuth « Application Web »,
   origines JavaScript autorisées `https://fimus.honowa.com` et `https://prefimus.honowa.com`
   (et `http://localhost:5000` pour le développement) ;
2. ajouter cet identifiant à `GOOGLE_CLIENT_IDS` (liste séparée par des virgules) dans le `.env` des
   deux serveurs, puis `php artisan config:cache` si le cache de configuration est actif ;
3. passer `--dart-define=FIMUS_GOOGLE_WEB_CLIENT_ID=<identifiant>` au `flutter build web` (à intégrer
   au script de la phase 5).

**État au 9 novembre 2026 — phase 4 en préproduction** :
- `tool/build_web.ps1` (dépôt Flutter) : `flutter build web --release --base-href /app/
  --no-web-resources-cdn`, puis vidage de `Backend/public/app/` (sauf `.htaccess`) et copie du build,
  allégé des variantes jamais chargées par un build dart2js/CanvasKit (`skwasm*`, `wimp*`,
  `webparagraph/`, `*.js.symbols`, `.last_build_id`) : 21,6 Mo au lieu de 45 ;
- `Backend/public/app/.htaccess` : `no-cache, must-revalidate` partout (les noms du build ne portent
  pas d'empreinte), un jour de cache sur `canvaskit/`, `icons/`, `assets/fonts/`, `assets/packages/`,
  types MIME `wasm`, CSP (`wasm-unsafe-eval`, `unsafe-inline`, hôtes des polices Google en attendant
  la §4.3, `accounts.google.com` car `google_sign_in_web` charge Google Identity dès le démarrage),
  `nosniff`, `X-Frame-Options: DENY` ;
- `routes/web.php` : `/app` → `/app/` en filet (Apache `mod_dir` le fait normalement avant Laravel) ;
- vérifié en local (`php artisan serve`, `.claude/launch.json` → `fimus-backend`) : `/app/` sert
  `index.html`, `application/wasm` sur les `.wasm`, écran d'accueil sans erreur console ;
- commits `8bba12e` puis `1c955c6` (CSP Google) sur `fimusbackoffice`, publiés en préprod par
  `/honowa-devops:deploy` ; `https://prefimus.honowa.com/app/` démarre, bannière PRÉPROD, en-têtes
  conformes, `/app` → `/app/` en 301.
- **Correction du plan** : depuis Flutter 3.3x, `flutter_service_worker.js` n'est plus qu'un talon qui
  **se désinscrit** (plus de cache « offline-first », §4.4 et §5.2 à relire) : l'app web a besoin du
  réseau pour démarrer ; la mise en cache repose sur HTTP seulement, d'où le `no-cache` + ETag.
- Reste de la phase 4 : lien « Ouvrir l'application web » sur la vitrine (§5.4), `"/app/ 200"` dans
  `sites.yaml` (§5.5), détection de nouvelle version (§5.3). Le build embarque le code de la phase 2
  non encore commité dans le dépôt Flutter.

---

## 4. Phase 3 — Ergonomie navigateur (≈ 1 à 2 jours)

- **4.1 Gabarit** : l'app est conçue en portrait téléphone. Dans `FimusApp.builder`, sur web et au-delà
  de 600 px de large, centrer le contenu dans un cadre de 480 px max sur fond neutre (couleur de
  `ColorScheme`), avec ombre `cardShadow`. Pas de refonte « desktop » en v1.
- **4.2 Interactions** : `ScrollBehavior` acceptant la souris et le pavé tactile
  (`MaterialScrollBehavior` + `PointerDeviceKind.mouse`), raccourcis Entrée sur les formulaires de
  connexion, focus visible. Sélection de texte dans les montants.
- **4.3 Polices et CSP** : `google_fonts` télécharge les polices à l'exécution ; soit les embarquer
  dans `assets/fonts` (`GoogleFonts.config.allowRuntimeFetching = false`), soit autoriser
  `fonts.googleapis.com` / `fonts.gstatic.com` dans la CSP (§5.2). Préférer l'embarquement : hors ligne
  et déterministe.
- **4.4 PWA** : `manifest.json` complet, `flutter_service_worker.js` généré par le build (mode
  `offline-first` par défaut) ; vérifier l'installation « Ajouter à l'écran d'accueil » sur Android
  Chrome, qui est l'usage probable pour les utilisateurs sans Play Store.
- **4.5 Titre et favicon** : `favicon.png` déjà présent, titre d'onglet « FIMUS ».

---

## 5. Phase 4 — Servir le build sous `/app` (backend, ≈ 1 jour)

- **5.1 Emplacement** : `Backend/public/app/` = contenu de `build/web` compilé avec
  `--base-href /app/`. Avec le `.htaccess` actuel, `/app/` est un dossier existant : Apache sert
  `index.html` sans passer par `index.php` ; les fichiers (`main.dart.js`, `assets/…`, `canvaskit/…`)
  sont servis directement. Avec la stratégie `#`, rien d'autre n'est requis côté routage.
  - Ajouter malgré tout `Route::get('/app', fn () => redirect('/app/'))` pour l'URL sans barre finale
    (la règle de réécriture actuelle redirige dans l'autre sens, c'est Apache qui gère `/app` →
    `/app/` par `mod_dir` ; à vérifier sur cPanel en recette).
- **5.2 En-têtes** (`Backend/public/app/.htaccess`, versionné avec le build) :
  - `Cache-Control: no-cache` sur `index.html`, `flutter_bootstrap.js`, `flutter_service_worker.js`,
    `version.json` (ce sont eux qui invalident le reste) ; `max-age` long sur `main.dart.js`,
    `assets/`, `canvaskit/` (le service worker les ré-empreinte à chaque build).
  - `Content-Security-Policy` adaptée à Flutter (`script-src 'self' 'wasm-unsafe-eval'`, `connect-src
    'self'`, `img-src 'self' data: blob:`, `worker-src 'self' blob:`), `X-Frame-Options: DENY`.
  - Types MIME `application/wasm` pour `sqlite3.wasm` et CanvasKit.
- **5.3 Détection de nouvelle version** : au retour en ligne, l'app lit `version.json` et propose de
  recharger si `build_number` a changé (équivalent web de la mise à jour Play Store obligatoire).
- **5.4 Vitrine** : lien « Ouvrir l'application web » sur `welcome.blade.php`, à côté des liens Play Store.
- **5.5 Inventaire honowa-ops** : ajouter `"/app/ 200"` aux `checks:` du site `fimus.honowa.com`
  (`sites.yaml`), via le dépôt honowa-ops.

---

## 6. Phase 5 — Chaîne de livraison (≈ 1 jour)

Le backend est déployé par les workflows GitHub de honowa-ops à partir du dépôt
`honowatech/fimusbackoffice` ; le dépôt Flutter est `honowatech/fimusflutter`. Le build web doit donc
**arriver dans le dépôt backend**.

- **6.1 Script local** `tool/build_web.ps1` (et `.sh`) : `flutter build web --release --base-href /app/
  --no-web-resources-cdn --dart-define=FIMUS_BUILD=<git describe>`, puis vidage et copie vers
  `Backend/public/app/`, puis rappel du commit à faire dans `Backend/`.
- **6.2 Automatisation (recommandée dès que le script est stable)** : action GitHub dans
  `fimusflutter`, déclenchée sur tag `web-v*`, qui construit et ouvre une **pull request** sur
  `fimusbackoffice` avec le contenu de `public/app/`. Pas de commit direct sur la branche déployée.
- **6.3 Publication** : `/honowa-devops:deploy fimus.honowa.com staging` (préprod), recette (§7), puis
  promotion en production sur accord explicite — rappel : la production est encore « à la main » dans
  `public_html/fimus.honowa.com` selon l'inventaire, à traiter avec le même accord.
- **6.4 Taille du dépôt backend** : chaque build ajoute ~10 à 30 Mo d'artefacts binaires à l'historique
  git. Acceptable à court terme ; si la cadence augmente, passer les artefacts hors git (release GitHub
  téléchargée par le workflow de déploiement).

---

## 7. Phase 6 — Recette et sécurité (≈ 1 à 2 jours)

Checklist à dérouler sur la préprod (`https://prefimus.honowa.com/app/`), Chrome Android et Chrome/Edge
de bureau, Safari iOS si possible :

- Connexion e-mail, inscription, réinitialisation par code, connexion Google (bouton web).
- `sync/pull` initial, saisie d'une dépense et d'une opération de dette, `sync/push`, vérification côté
  back-office Filament.
- Fermer l'onglet, rouvrir : données présentes (IndexedDB), session conservée, verrou PIN si activé.
- Mode hors ligne : couper le réseau, naviguer, saisir, rétablir, synchroniser ; la bannière « données
  non synchronisées » se comporte comme sur mobile.
- Multicompte : deux comptes sur le même navigateur, bases séparées (`monitrack_<id>.db` dans IndexedDB).
- Bascule d'environnement : impossible sur web (déduite de l'origine), bannière PRÉPROD visible sur
  `prefimus`.
- Scan QR via la caméra (HTTPS), graphiques `fl_chart`, changement de langue et de thème.
- Déconnexion : jeton effacé, base locale supprimée (`deleteDatabase` sur IndexedDB).
- Nouvelle version : déployer un build suivant, vérifier que l'app propose le rechargement.
- Sécurité : en-têtes (CSP, `X-Frame-Options`), aucun secret dans `main.dart.js` (les identifiants
  OAuth Web sont publics par nature ; vérifier qu'aucune clé serveur n'est embarquée), Lighthouse PWA.
- Performance : poids du premier chargement (voir résultat du build) et temps jusqu'au premier écran
  en 3G simulée ; si > 10 s, mesurer `--wasm` et le découpage différé (`deferred` imports) des écrans
  lourds.

---

## 8. Risques et points ouverts

1. **Données financières en clair dans IndexedDB** (et jeton dans `localStorage`). Mitigation v1 :
   verrou PIN, déconnexion qui purge, CSP stricte, pas de script tiers. À réévaluer si le web devient
   un canal majeur.
2. **Google Sign-In web** dépend d'une action manuelle (console Google Cloud + `.env` serveurs) :
   prévoir la connexion e-mail comme chemin principal tant que ce n'est pas fait.
3. **USSD impossible** : réglé le 1er janvier 2027, le module est retiré de la version web (§3.1).
4. **iOS Safari** : IndexedDB et WebAssembly y sont plus fragiles (éviction du stockage après 7 jours
   sans visite). À documenter plutôt qu'à corriger en v1.
5. **Production déployée manuellement** : prévoir la procédure (copie de `public/app/`) dans la
   documentation de déploiement, pour ne pas dépendre d'une personne.
6. **Taille du build** : CanvasKit embarqué (~1,5 Mo compressé) + `main.dart.js` ; mesure à faire
   après `--no-web-resources-cdn`.

---

## 9. Ordre de travail et estimation

| Phase | Contenu | Durée indicative |
|---|---|---|
| 0 | Valider les six décisions du §1 | ½ jour |
| 1 | Build qui démarre, coquille web, démarrage et base locale | 1–2 jours |
| 2 | `PlatformCapabilities`, USSD consultation, photos, Google web, écrans | 2–3 jours |
| 3 | Gabarit centré, souris/clavier, polices embarquées, PWA | 1–2 jours |
| 4 | `public/app`, en-têtes, version, vitrine, `sites.yaml` | 1 jour |
| 5 | Script de build, action GitHub, déploiement préprod | 1 jour |
| 6 | Recette et sécurité, puis production sur accord | 1–2 jours |

**Total : 8 à 12 jours** de développement, hors attente des actions manuelles (Google Cloud, accord de
mise en production). Les phases 3 et 4 peuvent avancer en parallèle de la phase 2.

Deux commits distincts à chaque étape (dépôt Flutter et dépôt backend), conformément aux conventions
de `docs/reste-a-faire.md` §1.

---

## Résultat du build d'essai (5 novembre 2026)

Commande : `flutter build web --release --base-href /app/` (Flutter 3.47.4, Dart 3.13.3), sans
aucune modification du code.

- **Compilation réussie** en 226 s, `EXIT=0`, `<base href="/app/">` bien injecté ; la « wasm dry run »
  passe aussi, donc `--wasm` est une option ouverte.
- `version.json` rend encore `app_name: monitrack`, `version 1.1.1`, `build_number 11` : c'est lui que
  lira la détection de nouvelle version (§5.3).
- Poids sur disque (`build/web`, 47 Mo) — ce que le navigateur télécharge réellement est bien moindre :

| Élément | Taille | Remarque |
|---|---|---|
| `main.dart.js` | 6,3 Mo | ~1,5 à 2 Mo une fois compressé par Apache (`mod_deflate`/brotli à activer) ; cible de réduction (imports différés) |
| `canvaskit/` | 37 Mo | contient **toutes** les variantes (standard, chromium, skwasm) ; le navigateur n'en charge qu'une (~6,5 Mo brut). Sans `--no-web-resources-cdn`, elles ne sont même pas servies depuis `/app` |
| `sqlite3.wasm` + `sqflite_sw.js` | 1,0 Mo | moteur SQLite ; à régénérer à la version verrouillée (§2) |
| `assets/` | 4 Mo | dont `logo_splash.png` 1,3 Mo (à réduire : il n'est utilisé que par le splash natif) et `NOTICES` 1,4 Mo (licences, servies compressées) |
| Polices d'icônes | 36 Ko | tree-shaking effectif |

Conclusion : **le blocage n'est pas la compilation mais l'exécution** (plugins natifs sans implémentation
web, §0.2). Le premier objectif mesurable de la phase 1 est donc `flutter run -d chrome` jusqu'à l'écran
d'accueil connecté, pas le build.

Dossier `build/` ignoré par git : rien de cet essai n'est versionné.
