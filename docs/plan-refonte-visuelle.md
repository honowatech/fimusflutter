# Fimus — plan de refonte visuelle (mobile et `/app`)

Objectif : que l'application ne se lise plus comme « une app Flutter par défaut », sur Android comme
dans le navigateur, sans toucher à la logique métier ni aux providers.

Réponse courte : oui, c'est faisable, et la plus grande partie de l'effet s'obtient dans un seul
fichier (`lib/utils/app_theme.dart`) et un seul écran (`lib/screens/main_screen.dart`).

---

## 0. Ce qui trahit Flutter aujourd'hui

Relevé sur `lib/` (ordres de grandeur, par recherche textuelle) :

| Signal | Où | Ampleur |
|---|---|---|
| Palette `ColorScheme.fromSeed` : surfaces teintées, cartes pastel | `app_theme.dart` | toute l'app |
| Aucun thème de composant : boutons, cartes, dialogues, snackbars, interrupteurs sont ceux de Material 3 | `app_theme.dart` (seul `inputDecorationTheme` est défini) | toute l'app |
| Barre du haut pleine couleur `primary` + `BottomNavigationBar` + bouton flottant rond | `main_screen.dart` | les 5 onglets |
| Onde d'encre (ripple) à chaque appui | défaut Material | partout |
| Icônes Material | `Icons.*` | ≈ 430 usages |
| `SnackBar` noire en bas d'écran | | ≈ 160 usages |
| `ListTile` / `Card` / `AlertDialog` bruts | | ≈ 85 / 75 / 40 usages |
| Roue `CircularProgressIndicator` comme seul état de chargement | | ≈ 30 usages, aucun squelette |
| Transitions `MaterialPageRoute` (zoom Android) | | ≈ 60 usages |
| Styles en dur : 11 rayons différents, 14 tailles de police, couleurs `Colors.*` | écrans | ≈ 155 / 205 / 200 usages |
| Web : gabarit téléphone étiré, pas de survol ni de curseur, texte non sélectionnable, pas de barre de défilement | | tout `/app` |

Limite à connaître : sur web, Flutter dessine dans un canevas. On peut rendre l'interface
indiscernable d'un site soigné à l'œil, mais la recherche dans la page (Ctrl+F), le clic droit natif et
le rendu exact du texte du navigateur resteront différents. Ce plan ne prétend pas les corriger.

---

## 1. Décisions à prendre avant de coder

1. **Direction visuelle.** Proposition : sobre, type application financière. Fonds neutres (blanc et
   gris très clair, pas de teinte), le bleu-vert `#07929C` réservé aux actions et aux éléments actifs,
   filets de 1 px plutôt que des ombres, montants en grand avec chiffres alignés.
2. **Règle « thème clair identique au pixel près ».** Elle est écrite en tête de `AppTheme` ; cette
   refonte la lève volontairement. À confirmer.
3. **Couleur choisie par l'utilisateur** (`ThemeProvider.primaryColor`). Proposition : la conserver,
   mais comme couleur d'accent seulement ; elle ne teinte plus les fonds.
4. **Icônes.** Proposition : un jeu au trait (Lucide ou Phosphor) derrière une classe `AppIcons`, pour
   pouvoir changer d'avis sans retoucher 430 lignes.
5. **Grand écran sur web.** Le plan web (§4.1) prévoit un cadre de 480 px centré. Alternative : menu
   latéral et contenu sur deux colonnes au-delà de 900 px. Plus de travail (≈ 2 jours), mais c'est ce
   qui fait passer `/app` d'« appli mobile dans un navigateur » à « application web ».
6. **Police.** Outfit est déjà en place et n'a rien de « Flutter » ; proposition : la garder,
   l'embarquer dans `assets/fonts` (déjà prévu au plan web §4.3) et vérifier qu'elle offre des
   chiffres à chasse fixe pour les montants, sinon prendre une seconde police pour les nombres.

---

## 2. Phase 1 — Thème global (≈ 2 jours)

Tout dans `app_theme.dart`, aucun écran modifié. C'est la phase au meilleur rendement.

- `ColorScheme` construit à la main : surfaces neutres, `surfaceTint` transparent, accent = couleur de
  marque. Variante sombre équivalente. Les couleurs sémantiques existantes (`warning`, `income`…)
  restent.
- Jetons dans une `ThemeExtension` : espacements (4/8/12/16/24/32), rayons (8/12/16), styles de texte
  dont un style « montant ».
- Thèmes de composants : barre du haut plate sur fond de page avec titre à gauche ; boutons de 48 px,
  rayon 12, sans élévation ; cartes à filet sans ombre ; dialogues et feuilles du bas à rayon 16 ;
  snackbar flottante ; interrupteurs, puces, séparateurs, listes, onglets.
- Retour d'appui : remplacer l'onde d'encre par une simple surbrillance.
- Transitions de page : glissement horizontal sur mobile, fondu court sur web.
- Défilement : suppression de l'effet d'étirement Android, barres de défilement visibles sur web.

Vérification : captures avant/après de 8 écrans clés, clair et sombre, mobile et web.

## 3. Phase 2 — Ossature de navigation (≈ 1,5 jour)

`main_screen.dart` :

- en-tête propre à chaque onglet (accueil : salutation, avatar, cloche) au lieu de la barre colorée ;
- barre d'onglets du bas redessinée (icône + libellé, indicateur discret) ;
- bouton flottant remplacé par une action contextuelle dans l'en-tête ou un bouton pleine largeur ;
- `expense_screen.dart` et `debt_screen.dart` : onglets internes en sélecteur segmenté plutôt qu'en
  `TabBar` Material ;
- selon la décision 5 : menu latéral au-delà de 900 px.

## 4. Phase 3 — Composants partagés (≈ 2 à 3 jours)

Dans `lib/widgets/` :

- `AppIcons` et bascule du jeu d'icônes ;
- `AmountText` (montant, devise, couleur revenu/dépense, chiffres alignés) ;
- ligne de liste maison (remplace `ListTile` dans les historiques et les réglages) ;
- `SectionHeader`, `EmptyState` illustré, squelettes de chargement ;
- `showAppToast` et `showAppConfirm` : un point d'entrée unique pour remplacer les `SnackBar` et
  `AlertDialog` ; migration mécanique des ≈ 200 appels ;
- sélecteurs de date et listes déroulantes en feuille du bas plutôt qu'en widgets Material.

## 5. Phase 4 — Écrans, par ordre de visibilité (≈ 5 à 7 jours)

1. Accueil (`home_screen.dart`) : carte de solde en tête, actions rapides redessinées, résumé hebdo.
2. Dépenses : historique, catégories, comptes, `account_detail_screen.dart`.
3. Dettes : `debt_screen.dart`, `debt_detail_screen.dart`.
4. Formulaires d'ajout (`add_*`) : même gabarit, bouton principal collé en bas.
5. Entrée : bienvenue, onboarding, connexion, inscription, mot de passe, verrouillage.
6. Profil, réglages, notifications.
7. Produits, personnel, USSD.

À chaque écran : suppression des tailles, rayons et couleurs en dur au profit des jetons.

## 6. Phase 5 — Spécificités navigateur (≈ 1,5 à 2 jours)

Fusionne avec la phase 3 du plan web (`plan-compatibilite-web.md` §4) :

- états de survol, curseur main, anneau de focus au clavier, Entrée pour valider ;
- texte sélectionnable (montants, références) ;
- largeurs maximales de contenu, formulaires centrés ;
- écran d'attente HTML aligné sur le premier écran Flutter pour éviter le saut visuel ;
- infobulles sur les boutons à icône seule.

## 7. Phase 6 — Recette (≈ 1 à 2 jours)

Clair et sombre, français et anglais, grande taille de police système, contrastes AA, fluidité sur un
Android d'entrée de gamme (pas de flou ni d'ombres lourdes), tests de rendu sur les composants
partagés.

---

## 8. Ordre et estimation

| Phase | Contenu | Durée |
|---|---|---|
| 1 | Thème global | 2 j |
| 2 | Navigation | 1,5 j |
| 3 | Composants partagés | 2 à 3 j |
| 4 | Écrans | 5 à 7 j |
| 5 | Navigateur | 1,5 à 2 j |
| 6 | Recette | 1 à 2 j |
| | **Total** | **13 à 17,5 j** |

Les phases 1 et 2 (≈ 3,5 jours) suffisent à faire disparaître l'essentiel de l'aspect « Flutter » ; le
reste peut être livré écran par écran, sans version intermédiaire incohérente puisque le thème
s'applique partout dès la phase 1.

## 9. Risques

- **Régressions en thème sombre** : chaque composant thémé doit être vérifié dans les deux modes.
- **Couleurs en dur restantes** (≈ 200) : elles jureront avec la nouvelle palette tant que la phase 4
  n'est pas passée sur l'écran concerné.
- **Poids du build web** : un jeu d'icônes et des polices embarquées ajoutent quelques centaines de
  Ko ; l'élagage des glyphes inutilisés au build limite le coût.
- **Travail en cours non commité** (compatibilité web, phase 2) : il touche les mêmes écrans ; le
  commiter avant d'ouvrir la phase 4.
