import 'package:flutter/widgets.dart';

/// Mobile : jamais affiché, le bouton Google natif de `LoginScreen` suffit.
class GoogleWebSignInButton extends StatelessWidget {
  const GoogleWebSignInButton({super.key, this.locale});

  /// Langue du libellé (`fr`, `en`), sans effet ici.
  final String? locale;

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
