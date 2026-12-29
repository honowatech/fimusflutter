import 'package:flutter/material.dart';

import '../utils/app_theme.dart';

/// Sélecteur segmenté piloté par un [TabController] : remplace la `TabBar`
/// Material (trait sous l'onglet) dans les onglets principaux.
///
/// - [scrollable] `false` : segments de largeur égale dans une piste grise
///   (2 ou 3 choix) ;
/// - [scrollable] `true` : pastilles défilant horizontalement (4 choix et plus).
///
/// Implémente [PreferredSizeWidget] pour rester utilisable dans
/// `AppBar.bottom`.
class SegmentedTabs extends StatelessWidget implements PreferredSizeWidget {
  const SegmentedTabs({
    super.key,
    required this.controller,
    required this.labels,
    this.scrollable = false,
  });

  final TabController controller;
  final List<String> labels;
  final bool scrollable;

  static const double _height = 40;

  @override
  Size get preferredSize => const Size.fromHeight(_height + AppSpacing.md);

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      // `animation` suit aussi le glissement du TabBarView : le segment
      // sélectionné change dès que la page dépasse la moitié.
      animation: controller.animation ?? controller,
      builder: (context, _) {
        final selected = (controller.animation?.value ?? controller.index)
            .round()
            .clamp(0, labels.length - 1);
        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: SizedBox(
            height: _height,
            child: scrollable
                ? _buildPills(context, selected)
                : _buildTrack(context, selected),
          ),
        );
      },
    );
  }

  Widget _buildTrack(BuildContext context, int selected) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: _Segment(
                label: labels[i],
                selected: i == selected,
                onTap: () => controller.animateTo(i),
                selectedColor: scheme.surface,
                selectedForeground: scheme.onSurface,
                radius: AppRadius.md - 3,
                outlined: false,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildPills(BuildContext context, int selected) {
    final scheme = Theme.of(context).colorScheme;
    return ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      itemCount: labels.length,
      separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.sm),
      itemBuilder: (context, i) => _Segment(
        label: labels[i],
        selected: i == selected,
        onTap: () => controller.animateTo(i),
        selectedColor: scheme.onSurface,
        selectedForeground: scheme.surface,
        radius: _height / 2,
        outlined: true,
        horizontalPadding: AppSpacing.lg,
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
    required this.label,
    required this.selected,
    required this.onTap,
    required this.selectedColor,
    required this.selectedForeground,
    required this.radius,
    required this.outlined,
    this.horizontalPadding = AppSpacing.sm,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color selectedColor;
  final Color selectedForeground;
  final double radius;
  final bool outlined;
  final double horizontalPadding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final borderRadius = BorderRadius.circular(radius);
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: borderRadius,
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            curve: Curves.easeOut,
            alignment: Alignment.center,
            padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
            decoration: BoxDecoration(
              color: selected ? selectedColor : Colors.transparent,
              borderRadius: borderRadius,
              border: outlined && !selected
                  ? Border.all(color: scheme.outlineVariant)
                  : null,
            ),
            // Le segment a une hauteur fixe : le libellé suit la taille de
            // police système jusqu'à ×1,3, au-delà il sortirait de la piste.
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.3,
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelLarge?.copyWith(
                  fontSize: 14,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color:
                      selected ? selectedForeground : scheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
