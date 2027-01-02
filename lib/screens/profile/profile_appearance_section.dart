import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:monitrack/l10n/app_localizations.dart';
import '../../providers/theme_provider.dart';
import '../../utils/app_theme.dart';
import 'profile_preference_block.dart';
import '../../widgets/app_icons.dart';
import '../../widgets/app_tappable.dart';

/// Bloc « Couleur du thème » : palette de couleurs de marque.
class ProfileBrandColorBlock extends StatelessWidget {
  const ProfileBrandColorBlock({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Padding(
      padding: kProfileBlockPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ProfilePreferenceBlockHeader(
            icon: AppIcons.palette,
            label: l10n.themeColor,
          ),
          const SizedBox(height: AppSpacing.md),
          Consumer<ThemeProvider>(
            builder: (context, themeProvider, child) {
              // Couleurs de marque proposées : ce sont des données, pas du
              // style, elles restent donc littérales.
              final colors = <Color, String>{
                ThemeProvider.defaultColor: l10n.colorBrand,
                Colors.deepOrange: l10n.colorOrange,
                Colors.blue: l10n.colorBlue,
                Colors.green: l10n.colorGreen,
                Colors.purple: l10n.colorPurple,
                Colors.red: l10n.colorRed,
                Colors.teal: l10n.colorTeal,
                Colors.indigo: l10n.colorIndigo,
                Colors.pink: l10n.colorPink,
              };
              return Wrap(
                spacing: AppSpacing.md,
                runSpacing: AppSpacing.md,
                children: colors.entries.map((entry) {
                  final c = entry.key;
                  final isSelected =
                      themeProvider.primaryColor.toARGB32() == c.toARGB32();
                  return Semantics(
                    button: true,
                    selected: isSelected,
                    label: entry.value,
                    child: AppTappable(
                      onTap: () => themeProvider.setPrimaryColor(c),
                      child: CircleAvatar(
                        backgroundColor: c,
                        radius: 18,
                        child: isSelected
                            ? const Icon(
                                AppIcons.check,
                                color: Colors.white,
                                size: 20,
                              )
                            : null,
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }
}
