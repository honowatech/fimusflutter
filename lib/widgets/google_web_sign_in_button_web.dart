import 'package:flutter/material.dart';
import 'package:google_sign_in_web/web_only.dart' as gsi_web;

/// Web : bouton officiel Google Identity Services. Le clic déclenche le flux
/// de connexion ; le résultat arrive par
/// `GoogleSignIn.instance.authenticationEvents`, écouté par `LoginScreen`.
///
/// Le bouton est un élément HTML (`HtmlElementView`) : il doit avoir une
/// hauteur fixe, d'où le `SizedBox`. Son thème suit la luminosité du thème
/// Flutter pour ne pas jurer dans l'écran de connexion.
class GoogleWebSignInButton extends StatelessWidget {
  const GoogleWebSignInButton({super.key, this.locale});

  /// Langue du libellé (`fr`, `en`).
  final String? locale;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      height: 44,
      child: Center(
        child: gsi_web.renderButton(
          configuration: gsi_web.GSIButtonConfiguration(
            type: gsi_web.GSIButtonType.standard,
            theme: isDark
                ? gsi_web.GSIButtonTheme.filledBlack
                : gsi_web.GSIButtonTheme.outline,
            size: gsi_web.GSIButtonSize.large,
            text: gsi_web.GSIButtonText.continueWith,
            shape: gsi_web.GSIButtonShape.pill,
            logoAlignment: gsi_web.GSIButtonLogoAlignment.left,
            minimumWidth: 280,
            locale: locale,
          ),
        ),
      ),
    );
  }
}
