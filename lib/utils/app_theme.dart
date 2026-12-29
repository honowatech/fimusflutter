import 'dart:math' as math;

import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Échelle d'espacement commune (docs/plan-refonte-visuelle.md, phase 1).
class AppSpacing {
  const AppSpacing._();

  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
}

/// Les trois rayons autorisés : petit (puces, cases), moyen (champs, boutons),
/// grand (cartes, dialogues, feuilles).
class AppRadius {
  const AppRadius._();

  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
}

/// Construction centralisée des thèmes de l'application.
///
/// Les deux thèmes partent de la couleur de marque (`seed`, choisie par
/// l'utilisateur via `ThemeProvider.primaryColor`), mais elle ne sert plus que
/// d'**accent** : les fonds sont neutres, au lieu de la palette teintée que
/// produit `ColorScheme.fromSeed`. Tous les composants Material sont thémés ici
/// pour que les écrans n'aient pas l'allure du Material 3 par défaut
/// (docs/plan-refonte-visuelle.md).
class AppTheme {
  const AppTheme._();

  static ThemeData light(Color seed) => _build(_scheme(seed, Brightness.light));

  static ThemeData dark(Color seed) => _build(_scheme(seed, Brightness.dark));

  // Fonds neutres de référence, communs au schéma et au calcul de l'accent.
  static const _lightSurface = Colors.white;
  static const _lightPage = Color(0xFFF6F7F8);
  static const _lightInverseSurface = Color(0xFF1C2024);
  static const _darkSurface = Color(0xFF171A1D);
  static const _darkPage = Color(0xFF0F1113);
  static const _darkInverseSurface = Color(0xFFECEFF1);

  /// Contraste minimal du texte courant (WCAG 2.1 AA).
  static const _minTextContrast = 4.5;

  /// Rapport de contraste WCAG entre deux couleurs opaques.
  static double _contrast(Color a, Color b) {
    final la = a.computeLuminance();
    final lb = b.computeLuminance();
    return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
  }

  /// Ajuste la seule luminosité de [color] (teinte et saturation conservées)
  /// jusqu'à atteindre le contraste AA sur [background] : vers le sombre sur
  /// un fond clair, vers le clair sur un fond sombre.
  static Color _readableOn(Color color, Color background) {
    final darken = background.computeLuminance() > 0.5;
    final hsl = HSLColor.fromColor(color);
    var lightness = hsl.lightness;
    var result = color;
    while (_contrast(result, background) < _minTextContrast &&
        (darken ? lightness > 0 : lightness < 1)) {
      lightness = (lightness + (darken ? -0.01 : 0.01)).clamp(0.0, 1.0);
      result = hsl.withLightness(lightness).toColor();
    }
    return result;
  }

  /// Accent lisible dans le mode demandé : il sert de couleur de texte (liens,
  /// boutons texte) et de fond de bouton plein, donc il doit tenir 4,5:1 sur
  /// le fond de page comme sur les cartes. En clair, la couleur choisie est
  /// assombrie juste ce qu'il faut (la couleur de marque #07929C devient
  /// #067B84) ; en sombre, elle est éclaircie et un peu désaturée.
  static Color _accent(Color seed, Brightness brightness) {
    final hsl = HSLColor.fromColor(seed);
    if (brightness == Brightness.light) {
      final base =
          hsl.lightness <= 0.42 ? seed : hsl.withLightness(0.42).toColor();
      // Le fond de page est le plus sombre des fonds clairs : s'il passe, les
      // cartes blanches passent aussi.
      return _readableOn(base, _lightPage);
    }
    final base = hsl
        .withLightness(math.max(hsl.lightness, 0.50))
        .withSaturation(math.min(hsl.saturation, 0.62))
        .toColor();
    return _readableOn(base, _darkSurface);
  }

  static ColorScheme _scheme(Color seed, Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final accent = _accent(seed, brightness);
    // Texte sur bouton plein : celui du blanc ou du noir qui contraste le plus.
    const darkInk = Color(0xFF0F1113);
    final onAccent =
        _contrast(Colors.white, accent) >= _contrast(darkInk, accent)
            ? Colors.white
            : darkInk;

    final surface = isDark ? _darkSurface : _lightSurface;
    final onSurface =
        isDark ? const Color(0xFFECEFF1) : const Color(0xFF14181B);
    final accentContainer = Color.alphaBlend(
      accent.withValues(alpha: isDark ? 0.20 : 0.12),
      surface,
    );
    final accentHsl = HSLColor.fromColor(accent);
    final onAccentContainer = isDark
        ? accentHsl.withLightness(math.max(accentHsl.lightness, 0.78)).toColor()
        : accentHsl.withLightness(accentHsl.lightness * 0.72).toColor();

    // `fromSeed` ne sert plus qu'à fournir les rôles non redéfinis (erreur,
    // tertiaire…) ; tout ce qui se voit est remplacé ci-dessous.
    return ColorScheme.fromSeed(seedColor: seed, brightness: brightness)
        .copyWith(
      primary: accent,
      onPrimary: onAccent,
      primaryContainer: accentContainer,
      onPrimaryContainer: onAccentContainer,
      secondary: accent,
      onSecondary: onAccent,
      secondaryContainer: accentContainer,
      onSecondaryContainer: onAccentContainer,
      surface: surface,
      onSurface: onSurface,
      onSurfaceVariant:
          isDark ? const Color(0xFF9BA5AE) : const Color(0xFF5B6670),
      surfaceDim: isDark ? const Color(0xFF0F1113) : const Color(0xFFE1E4E7),
      surfaceBright:
          isDark ? const Color(0xFF2C3237) : Colors.white,
      surfaceContainerLowest:
          isDark ? const Color(0xFF0B0D0E) : Colors.white,
      surfaceContainerLow:
          isDark ? const Color(0xFF1B1F22) : const Color(0xFFF1F3F4),
      surfaceContainer:
          isDark ? const Color(0xFF1F2327) : const Color(0xFFECEEF0),
      surfaceContainerHigh:
          isDark ? const Color(0xFF252A2E) : const Color(0xFFE7EAEC),
      surfaceContainerHighest:
          isDark ? const Color(0xFF2C3237) : const Color(0xFFE1E4E7),
      // Bordure des champs, cases et boutons à contour : 3:1 sur la page et
      // sur les cartes, seuil des éléments d'interface.
      outline: isDark ? const Color(0xFF5C6872) : const Color(0xFF828F9D),
      outlineVariant:
          isDark ? const Color(0xFF2A3035) : const Color(0xFFE3E6E9),
      inverseSurface: isDark ? _darkInverseSurface : _lightInverseSurface,
      onInverseSurface:
          isDark ? const Color(0xFF171A1D) : const Color(0xFFF2F4F5),
      // Action des toasts : l'accent de l'autre mode, lisible sur leur fond.
      inversePrimary: _readableOn(
        _accent(seed, isDark ? Brightness.light : Brightness.dark),
        isDark ? _darkInverseSurface : _lightInverseSurface,
      ),
      surfaceTint: Colors.transparent,
    );
  }

  /// Fond de page : un cran sous `surface`, pour que cartes et champs s'en
  /// détachent par un simple filet, sans ombre.
  static Color _pageBackground(ColorScheme scheme) =>
      scheme.brightness == Brightness.dark ? _darkPage : _lightPage;

  static TextTheme _textTheme(ColorScheme scheme) {
    final base = GoogleFonts.outfitTextTheme().apply(
      bodyColor: scheme.onSurface,
      displayColor: scheme.onSurface,
    );
    return base.copyWith(
      headlineSmall: base.headlineSmall?.copyWith(fontWeight: FontWeight.w600),
      // Sert aussi de titre de barre supérieure.
      titleLarge: base.titleLarge?.copyWith(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
      ),
      titleMedium: base.titleMedium?.copyWith(fontWeight: FontWeight.w600),
      titleSmall: base.titleSmall?.copyWith(fontWeight: FontWeight.w600),
      labelLarge: base.labelLarge?.copyWith(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        letterSpacing: 0,
      ),
    );
  }

  static ThemeData _build(ColorScheme scheme) {
    final isDark = scheme.brightness == Brightness.dark;
    final textTheme = _textTheme(scheme);
    final page = _pageBackground(scheme);

    final fieldShape = BorderRadius.circular(AppRadius.md);
    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.md),
    );
    final largeShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.lg),
    );
    const buttonMinSize = Size(64, 48);
    const buttonPadding = EdgeInsets.symmetric(horizontal: 20, vertical: 12);

    return ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      textTheme: textTheme,
      scaffoldBackgroundColor: page,
      canvasColor: scheme.surface,
      // Même densité partout : par défaut Flutter resserre les composants sur
      // ordinateur, ce qui donnait deux rendus différents entre mobile et web.
      visualDensity: VisualDensity.standard,

      // Retour d'appui : une surbrillance sobre plutôt que l'onde d'encre.
      splashFactory: NoSplash.splashFactory,
      splashColor: Colors.transparent,
      highlightColor: scheme.onSurface.withValues(alpha: 0.06),
      // Un peu plus marqué en sombre, où 4 % ne se voyaient pas au survol.
      hoverColor: scheme.onSurface.withValues(alpha: isDark ? 0.08 : 0.05),
      focusColor: scheme.primary.withValues(alpha: 0.12),

      pageTransitionsTheme: PageTransitionsTheme(
        builders: {
          for (final platform in TargetPlatform.values)
            platform: kIsWeb || platform != TargetPlatform.android
                ? const _FadePageTransitionsBuilder()
                : const _SlidePageTransitionsBuilder(),
          if (!kIsWeb)
            TargetPlatform.iOS: const CupertinoPageTransitionsBuilder(),
        },
      ),

      appBarTheme: AppBarTheme(
        backgroundColor: page,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),

      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surface,
        border: OutlineInputBorder(borderRadius: fieldShape),
        enabledBorder: OutlineInputBorder(
          borderRadius: fieldShape,
          borderSide: BorderSide(color: scheme.outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: fieldShape,
          borderSide: BorderSide(color: scheme.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: fieldShape,
          borderSide: BorderSide(color: scheme.error, width: 1.0),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: fieldShape,
          borderSide: BorderSide(color: scheme.error, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
      ),

      // `ElevatedButton` est le bouton d'action principal des écrans : plein,
      // à plat, comme `FilledButton`.
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          disabledBackgroundColor: scheme.onSurface.withValues(alpha: 0.10),
          disabledForegroundColor: scheme.onSurface.withValues(alpha: 0.38),
          elevation: 0,
          shadowColor: Colors.transparent,
          minimumSize: buttonMinSize,
          padding: buttonPadding,
          shape: buttonShape,
          textStyle: textTheme.labelLarge,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: buttonMinSize,
          padding: buttonPadding,
          shape: buttonShape,
          textStyle: textTheme.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: scheme.onSurface,
          side: BorderSide(color: scheme.outline),
          minimumSize: buttonMinSize,
          padding: buttonPadding,
          shape: buttonShape,
          textStyle: textTheme.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.sm),
          ),
          textStyle: textTheme.labelLarge,
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.primaryContainer,
        foregroundColor: scheme.primary,
        elevation: 0,
        focusElevation: 0,
        hoverElevation: 0,
        highlightElevation: 0,
        shape: largeShape,
      ),

      cardTheme: CardThemeData(
        color: scheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: largeShape,
        titleTextStyle: textTheme.titleLarge,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surface,
        modalBackgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        modalElevation: 0,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: scheme.inverseSurface,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: scheme.onInverseSurface,
        ),
        actionTextColor: scheme.inversePrimary,
        elevation: 0,
        shape: buttonShape,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: scheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 3,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: largeShape,
      ),
      timePickerTheme: TimePickerThemeData(
        backgroundColor: scheme.surface,
        elevation: 0,
        shape: largeShape,
      ),

      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: scheme.surface,
        elevation: 0,
        type: BottomNavigationBarType.fixed,
        selectedItemColor: scheme.primary,
        unselectedItemColor: scheme.onSurfaceVariant,
        selectedLabelStyle: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
        unselectedLabelStyle: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w500,
        ),
      ),
      tabBarTheme: TabBarThemeData(
        dividerColor: Colors.transparent,
        labelStyle: textTheme.titleSmall,
        unselectedLabelStyle: textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.w500,
        ),
      ),

      listTileTheme: ListTileThemeData(
        iconColor: scheme.onSurfaceVariant,
        titleTextStyle: textTheme.bodyLarge,
        subtitleTextStyle: textTheme.bodyMedium?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant,
        thickness: 1,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: scheme.surface,
        side: BorderSide(color: scheme.outlineVariant),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
        labelStyle: textTheme.labelLarge?.copyWith(fontSize: 13),
      ),
      // Interrupteur plein, sans le contour ni la pastille grise de Material 3.
      switchTheme: SwitchThemeData(
        // Pastille blanche, sauf sur une piste active claire (thème sombre)
        // où elle prend la couleur du texte sur accent pour rester visible.
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return scheme.surface.withValues(alpha: 0.7);
          }
          return states.contains(WidgetState.selected)
              ? scheme.onPrimary
              : Colors.white;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return states.contains(WidgetState.disabled)
                ? scheme.primary.withValues(alpha: 0.4)
                : scheme.primary;
          }
          // Piste inactive : 3:1 sur la carte, sinon l'interrupteur éteint
          // (pastille blanche sur gris très clair) ne se distingue pas.
          return scheme.outline;
        }),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
        thumbIcon: const WidgetStatePropertyAll(null),
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
        side: BorderSide(color: scheme.outline, width: 1.5),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.primary,
        linearTrackColor: scheme.surfaceContainerHighest,
      ),
      scrollbarTheme: ScrollbarThemeData(
        thickness: const WidgetStatePropertyAll(6),
        radius: const Radius.circular(3),
        thumbColor: WidgetStatePropertyAll(
          scheme.onSurface.withValues(alpha: 0.25),
        ),
      ),
      // Infobulles : un court délai au survol, pour qu'elles n'apparaissent
      // pas dès que le pointeur traverse une barre d'icônes.
      tooltipTheme: TooltipThemeData(
        waitDuration: const Duration(milliseconds: 500),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: scheme.inverseSurface,
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
        textStyle: textTheme.bodySmall?.copyWith(
          color: scheme.onInverseSurface,
        ),
      ),
    );
  }
}

/// Défilement sans l'effet d'étirement (ou de halo) d'Android en bout de
/// liste, qui signe une application Flutter/Material.
///
/// Sur le web, les listes horizontales (pastilles, carrousels, onglets) se
/// font aussi glisser à la souris : sans cela, elles ne défilent qu'avec
/// Maj + molette.
class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior({this.mouseDrag = kIsWeb});

  /// Autorise le défilement par glisser à la souris.
  final bool mouseDrag;

  @override
  Set<PointerDeviceKind> get dragDevices => mouseDrag
      ? {...super.dragDevices, PointerDeviceKind.mouse}
      : super.dragDevices;

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) =>
      child;
}

/// Fondu court entre deux pages (web et ordinateur).
class _FadePageTransitionsBuilder extends PageTransitionsBuilder {
  const _FadePageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return FadeTransition(
      opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
      child: child,
    );
  }
}

/// Glissement horizontal léger avec fondu (Android), à la place du zoom
/// Material.
class _SlidePageTransitionsBuilder extends PageTransitionsBuilder {
  const _SlidePageTransitionsBuilder();

  static final _offset = Tween<Offset>(
    begin: const Offset(0.08, 0),
    end: Offset.zero,
  ).chain(CurveTween(curve: Curves.easeOutCubic));

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return SlideTransition(
      position: animation.drive(_offset),
      child: FadeTransition(
        opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
        child: child,
      ),
    );
  }
}

/// Styles de texte pour les montants : chiffres à chasse fixe, pour que les
/// colonnes de nombres s'alignent.
extension AppTextStyles on TextTheme {
  TextStyle? get amountLarge => headlineMedium?.copyWith(
        fontWeight: FontWeight.w600,
        letterSpacing: -0.5,
        fontFeatures: const [FontFeature.tabularFigures()],
      );

  TextStyle? get amount => titleMedium?.copyWith(
        fontFeatures: const [FontFeature.tabularFigures()],
      );
}

/// Jetons de couleur sémantiques dérivés du [ColorScheme] courant.
///
/// Les widgets avaient historiquement des couleurs littérales
/// (`Colors.orange.shade800` pour un avertissement, `Colors.blue.shade50` pour
/// un bandeau informatif…) illisibles en thème sombre. Ces extensions donnent
/// un couple « conteneur / contenu » qui reste contrasté dans les deux modes,
/// en conservant la teinte attendue en clair.
extension AppSemanticColors on ColorScheme {
  bool get _isDark => brightness == Brightness.dark;

  /// Choisit une couleur selon la luminosité du thème courant.
  ///
  /// Utile pour les rares teintes d'identité (avatars de catégorie, bannière
  /// DEV…) qu'on veut garder **à l'identique en clair** tout en leur donnant
  /// une variante lisible en sombre.
  Color tone({required Color light, required Color dark}) =>
      _isDark ? dark : light;

  /// Teinte d'avertissement (orange/ambre) lisible dans les deux thèmes.
  Color get warning => _isDark
      ? const Color(0xFFFFB951) // ambre désaturé, contraste AA sur fond sombre
      : const Color(0xFFB75300); // orange foncé : 4,5:1 sur le fond de page

  /// Fond des bandeaux et cartouches d'avertissement.
  Color get warningContainer =>
      _isDark ? const Color(0xFF4A3100) : const Color(0xFFFFF8E1);

  /// Texte et icônes posés sur [warningContainer].
  Color get onWarningContainer =>
      _isDark ? const Color(0xFFFFDFA8) : const Color(0xFFBA5100);

  /// Bordure des cartouches d'avertissement.
  Color get warningOutline =>
      _isDark ? const Color(0xFF7A5400) : const Color(0xFFFFE082);

  /// Teinte informative (bleu) lisible dans les deux thèmes.
  Color get info =>
      _isDark ? const Color(0xFF9CCAFF) : const Color(0xFF1565C0);

  /// Fond des bandeaux informatifs.
  Color get infoContainer =>
      _isDark ? const Color(0xFF00325B) : const Color(0xFFE3F2FD);

  /// Texte et icônes posés sur [infoContainer].
  Color get onInfoContainer =>
      _isDark ? const Color(0xFFD3E4FF) : const Color(0xFF0D47A1);

  /// Bordure des bandeaux informatifs.
  Color get infoOutline =>
      _isDark ? const Color(0xFF17497B) : const Color(0xFF90CAF9);

  /// Teinte de succès (vert) lisible dans les deux thèmes.
  Color get success =>
      _isDark ? const Color(0xFF7BDC9A) : const Color(0xFF2E7D32);

  /// Teinte de dépense / montant négatif.
  Color get expense =>
      _isDark ? const Color(0xFFFF8A80) : const Color(0xFFDC211C);

  /// Teinte de revenu / montant positif.
  Color get income =>
      _isDark ? const Color(0xFF69F0AE) : const Color(0xFF008336);

  /// Ombre discrète des cartes, plus marquée en sombre pour rester perceptible.
  Color get cardShadow => _isDark
      ? Colors.black.withValues(alpha: 0.30)
      : Colors.black.withValues(alpha: 0.04);
}
