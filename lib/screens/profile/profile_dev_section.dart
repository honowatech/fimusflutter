import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../utils/app_theme.dart';
import '../../widgets/environment_switch_card.dart';

/// Carte « Environnement » du profil : bascule production / préproduction
/// en un clic. Réservée au compte administrateur (`super_admin`), et toujours
/// visible en debug pour le développement.
///
/// Le widget se replie sur [SizedBox.shrink] pour tout autre utilisateur.
class ProfileDevEnvironmentSection extends StatelessWidget {
  const ProfileDevEnvironmentSection({super.key});

  @override
  Widget build(BuildContext context) {
    final isAdmin = context.select<AuthProvider, bool>((a) => a.isSuperAdmin);
    if (!isAdmin && !kDebugMode) return const SizedBox.shrink();

    return const Column(
      children: [
        SizedBox(height: AppSpacing.lg),
        EnvironmentSwitchCard(),
      ],
    );
  }
}
