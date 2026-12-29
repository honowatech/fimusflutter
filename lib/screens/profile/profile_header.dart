import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:monitrack/l10n/app_localizations.dart';
import '../../providers/auth_provider.dart';
import '../../providers/profile_provider.dart';
import '../../utils/app_theme.dart';
import 'dialogs/profile_identity_dialog.dart';
import '../../widgets/app_icons.dart';

/// En-tête du profil : bandeau photo + identité, et action d'édition.
///
/// N'écoute que le nom affiché (`context.select`) au lieu de tout
/// [ProfileProvider] : un changement de pays, de devise ou de type de profil
/// ne reconstruit plus le bandeau.
class ProfileSliverAppBar extends StatelessWidget {
  const ProfileSliverAppBar({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final fullName = context.select<ProfileProvider, String>(
      (provider) =>
          '${provider.profile.firstName} ${provider.profile.lastName}',
    );

    return SliverAppBar(
      pinned: true,
      expandedHeight: 180.0, // Reduced height (was ~230 previously)
      // En-tête neutre, sur le fond de page : l'avatar porte seul l'accent.
      backgroundColor: theme.scaffoldBackgroundColor,
      foregroundColor: theme.colorScheme.onSurface,
      elevation: 0,
      actions: [
        IconButton(
          icon: const Icon(AppIcons.edit),
          onPressed: () => showEditNameDialog(context),
          tooltip: l10n.editProfileInfo,
        ),
      ],
      flexibleSpace: FlexibleSpaceBar(
        centerTitle: true,
        title: Text(
          fullName,
          style: theme.textTheme.titleMedium?.copyWith(
            color: theme.colorScheme.onSurface,
          ),
        ),
        background: Container(
          color: theme.scaffoldBackgroundColor,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(height: AppSpacing.xl),
              Consumer<AuthProvider>(
                builder: (context, authProvider, _) {
                  final photoUrl = authProvider.user?['photoUrl'];
                  return CircleAvatar(
                    radius: 35, // Reduced size
                    backgroundColor: theme.colorScheme.primaryContainer,
                    backgroundImage: (photoUrl != null && photoUrl.isNotEmpty)
                        ? NetworkImage(photoUrl)
                        : null,
                    child: (photoUrl == null || photoUrl.isEmpty)
                        ? Icon(
                            AppIcons.profileSelected,
                            size: 40,
                            color: theme.colorScheme.onPrimaryContainer,
                          )
                        : null,
                  );
                },
              ),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }
}

/// Barre d'onglets épinglée sous l'en-tête (Mon compte / Paramètres).
class ProfileTabBarSliver extends StatelessWidget {
  const ProfileTabBarSliver({super.key, required this.controller});

  final TabController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return SliverPersistentHeader(
      pinned: true,
      delegate: ProfileSliverTabBarDelegate(
        TabBar(
          controller: controller,
          labelColor: theme.colorScheme.primary,
          unselectedLabelColor: theme.colorScheme.onSurfaceVariant,
          indicatorColor: theme.colorScheme.primary,
          indicatorSize: TabBarIndicatorSize.tab,
          tabs: [
            Tab(
              icon: const Icon(AppIcons.profile),
              text: l10n.myAccount,
            ),
            Tab(
              icon: const Icon(AppIcons.settings),
              text: l10n.settings,
            ),
          ],
        ),
      ),
    );
  }
}

class ProfileSliverTabBarDelegate extends SliverPersistentHeaderDelegate {
  final TabBar tabBar;

  ProfileSliverTabBarDelegate(this.tabBar);

  @override
  double get minExtent => tabBar.preferredSize.height;
  @override
  double get maxExtent => tabBar.preferredSize.height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Container(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: tabBar,
    );
  }

  @override
  bool shouldRebuild(ProfileSliverTabBarDelegate oldDelegate) {
    // Le bandeau porte les couleurs du thème et les libellés traduits : sans
    // reconstruction, il gardait l'ancien fond après un changement de thème.
    return oldDelegate.tabBar != tabBar;
  }
}
