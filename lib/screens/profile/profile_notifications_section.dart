import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:monitrack/l10n/app_localizations.dart';
import '../../services/notification_permission_service.dart';
import '../../utils/app_theme.dart';
import '../../widgets/app_list_row.dart';
import '../../widgets/settings_section_card.dart';
import '../notification_settings_screen.dart';
import '../../widgets/app_icons.dart';

/// Entrée de menu vers l'écran dédié aux notifications
/// (autorisation système, catégories, heures calmes).
class ProfileNotificationsSection extends StatelessWidget {
  const ProfileNotificationsSection({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;

    return SettingsSectionCard(
      children: [
        Consumer<NotificationPermissionService>(
          builder: (context, permService, _) {
            final denied = permService.isDenied;
            return AppListRow(
              icon: denied ? AppIcons.notificationsOff : AppIcons.notifications,
              iconColor: denied ? scheme.warning : null,
              title: l10n.notificationSettingsTitle,
              subtitle: denied
                  ? l10n.notificationPermissionDenied
                  : l10n.notificationSettingsSubtitle,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const NotificationSettingsScreen(),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}
