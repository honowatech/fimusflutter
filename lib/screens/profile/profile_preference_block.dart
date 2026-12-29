import 'package:flutter/material.dart';

import '../../utils/app_theme.dart';

/// Padding commun à tous les blocs de la carte « Préférences ».
const EdgeInsets kProfileBlockPadding = EdgeInsets.symmetric(
  horizontal: AppSpacing.lg,
  vertical: AppSpacing.md,
);

/// En-tête (icône atténuée + titre) d'un bloc de la carte « Préférences »
/// (langue, pays, devise, couleur du thème).
class ProfilePreferenceBlockHeader extends StatelessWidget {
  const ProfilePreferenceBlockHeader({
    super.key,
    required this.icon,
    required this.label,
  });

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Icon(
          icon,
          size: 20,
          color: theme.colorScheme.onSurfaceVariant,
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleSmall,
          ),
        ),
      ],
    );
  }
}
