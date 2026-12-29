import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/app_config_provider.dart';
import '../utils/app_theme.dart';
import 'app_icons.dart';

class DevModeBanner extends StatelessWidget {
  const DevModeBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<AppConfigProvider>(
      builder: (context, appConfig, child) {
        if (!appConfig.isPreprod) {
          return const SizedBox.shrink();
        }

        // Bandeau d'alerte volontairement très visible : teinte ambre fixe en
        // clair, légèrement assombrie en sombre pour ne pas éblouir, avec un
        // contenu toujours blanc (contraste > 7:1 dans les deux cas).
        final scheme = Theme.of(context).colorScheme;
        final bannerBackground = scheme.tone(
          light: const Color(0xFFFF6F00), // Colors.amber.shade900 historique
          dark: const Color(0xFF8A3D00),
        );

        return Container(
          width: double.infinity,
          color: bannerBackground,
          // La couleur du bandeau couvre aussi la barre de statut : sans cela
          // la zone restait noire, avec des icônes système illisibles.
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.xs,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    AppIcons.experimental,
                    color: Colors.white,
                    size: 16,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Flexible(
                    child: Text(
                      'PRÉPROD : ${appConfig.environment.host} (${appConfig.activeDatabaseName})',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
