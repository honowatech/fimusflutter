import 'package:flutter/material.dart';
import 'package:monitrack/l10n/app_localizations.dart';
import 'home_screen.dart';
import 'profile_screen.dart';
import 'expense_screen.dart';
import 'ussd_screen.dart';
import 'debt_screen.dart';
import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/notification_provider.dart';
import '../providers/notification_preferences_provider.dart';
import '../providers/profile_provider.dart';
import '../services/notification_permission_service.dart';
import '../services/notification_service.dart';
import '../services/alerts/local_alerts_hook.dart';
import '../utils/app_theme.dart';
import 'notifications_screen.dart';
import 'products_screen.dart';
import 'staff_screen.dart';
import '../widgets/app_icons.dart';

class MainScreen extends StatefulWidget {
  static final GlobalKey<MainScreenState> globalKey = GlobalKey<MainScreenState>();

  MainScreen({Key? key}) : super(key: key ?? globalKey);

  static MainScreenState? of(BuildContext context) =>
      context.findAncestorStateOfType<MainScreenState>() ?? globalKey.currentState;

  @override
  State<MainScreen> createState() => MainScreenState();
}

class MainScreenState extends State<MainScreen> with WidgetsBindingObserver {
  int _selectedIndex = 0;
  late PageController _pageController;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: _selectedIndex);
    WidgetsBinding.instance.addObserver(this);

    // Listen to connectivity changes to sync when connection is restored
    _connectivitySubscription = Connectivity().onConnectivityChanged.listen((List<ConnectivityResult> results) {
      if (!results.contains(ConnectivityResult.none)) {
        if (mounted) {
          context.read<AuthProvider>().syncNow(context);
        }
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      NotificationService().syncFcmToken();
      if (mounted) {
        final permissionService = context.read<NotificationPermissionService>();
        try {
          // On se contente de relever l'état de la permission : la demande
          // elle-même est contextualisée (bandeau d'accueil et écran
          // Profil > Notifications). La relancer à chaque montage ne servait
          // à rien — le système ne réaffiche pas la boîte de dialogue une fois
          // la décision prise — et privait l'utilisateur de toute explication.
          await permissionService.checkPermission();
        } catch (e) {
          debugPrint('Error requesting notification permission: $e');
        }
      }
      if (mounted) {
        context.read<NotificationProvider>().fetch();
        context.read<NotificationPreferencesProvider>().fetchPreferences();
      }
      // Tap / action issus d'une notification (cold start, prefs, FCM).
      await NotificationService().consumePendingOnLaunch();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _connectivitySubscription?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state != AppLifecycleState.resumed) return;
    // Un bouton de notification (« Confirmer » / « Annuler ») appuyé pendant
    // que l'app était en tâche de fond est traité dans un isolat séparé, qui
    // ne peut que persister l'intention. On la relit à chaque reprise.
    // drain() ne fait rien tant que le verrou PIN n'est pas levé : si
    // _AuthGate réaffiche LockScreen, c'est LockScreen qui relancera le rejeu.
    NotificationService().consumePendingOnLaunch();
    // Rattrapage des alertes locales retenues pendant les heures calmes :
    // sans ce passage, une alerte différée n'apparaîtrait qu'à la prochaine
    // opération de l'utilisateur.
    runLocalAlerts(context);
  }

  void setSelectedIndex(int index) {
    setState(() {
      _selectedIndex = index;
    });
    if (_pageController.hasClients) {
      _pageController.animateToPage(
        index,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  void _onItemTapped(int index) {
    setSelectedIndex(index);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final profileProvider = Provider.of<ProfileProvider>(context);
    final profile = profileProvider.profile;

    final Widget specializedPage;
    final String specializedLabel;
    final IconData specializedIcon;
    final IconData specializedSelectedIcon;

    if (profile.hasProducts) {
      specializedPage = ProductsScreen(key: ProductsScreen.globalKey);
      specializedLabel = l10n.navProducts;
      specializedIcon = AppIcons.products;
      specializedSelectedIcon = AppIcons.productsSelected;
    } else if (profile.hasStaff) {
      specializedPage = StaffScreen(key: StaffScreen.globalKey);
      specializedLabel = l10n.navStaff;
      specializedIcon = AppIcons.badge;
      specializedSelectedIcon = AppIcons.badge;
    } else {
      specializedPage = UssdScreen(key: UssdScreen.globalKey);
      specializedLabel = l10n.ussdMenu;
      specializedIcon = AppIcons.ussd;
      specializedSelectedIcon = AppIcons.ussd;
    }

    final List<Widget> pages = [
      HomeScreen(),
      ExpenseScreen(),
      DebtScreen(),
      specializedPage,
      ProfileScreen(),
    ];

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final titles = [
      l10n.home,
      l10n.expenses,
      l10n.debtsAndReceivables,
      specializedLabel,
      l10n.profile,
    ];
    final hasAddAction = _selectedIndex >= 1 && _selectedIndex <= 3;

    void onAdd() {
      if (_selectedIndex == 1) {
        ExpenseScreen.globalKey.currentState?.handleFabPress();
      } else if (_selectedIndex == 2) {
        DebtScreen.globalKey.currentState?.handleFabPress();
      } else if (_selectedIndex == 3) {
        if (profile.hasProducts) {
          ProductsScreen.globalKey.currentState?.handleFabPress();
        } else if (profile.hasStaff) {
          StaffScreen.globalKey.currentState?.handleFabPress();
        } else {
          UssdScreen.globalKey.currentState?.handleFabPress();
        }
      }
    }

    return Scaffold(
      // En-tête à plat, sur le fond de page : grand titre de l'onglet à
      // gauche, actions à droite. L'ancien bouton flottant « + » devient une
      // action d'en-tête, visible sur les onglets qui créent quelque chose.
      appBar: AppBar(
        toolbarHeight: 64,
        titleSpacing: AppSpacing.lg,
        title: Text(
          titles[_selectedIndex.clamp(0, titles.length - 1)],
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
          ),
        ),
        actions: [
          if (hasAddAction)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.xs),
              child: FilledButton.icon(
                onPressed: onAdd,
                icon: const Icon(AppIcons.add, size: 18),
                label: Text(l10n.add),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 36),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: const StadiumBorder(),
                  textStyle: theme.textTheme.labelLarge?.copyWith(fontSize: 14),
                ),
              ),
            ),
          Consumer<NotificationProvider>(
            builder: (context, notificationProvider, child) {
              final unread = notificationProvider.unreadCount;
              return IconButton(
                tooltip: l10n.notifications,
                icon: Badge(
                  isLabelVisible: unread > 0,
                  label: Text(unread > 99 ? '99+' : unread.toString()),
                  backgroundColor: scheme.error,
                  textColor: scheme.onError,
                  child: const Icon(AppIcons.notifications),
                ),
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const NotificationsScreen()),
                  );
                },
              );
            },
          ),
          const SizedBox(width: AppSpacing.sm),
        ],
      ),
      body: PageView(
        controller: _pageController,
        onPageChanged: (index) {
          setState(() {
            _selectedIndex = index;
          });
        },
        children: pages,
      ),
      bottomNavigationBar: _BottomNav(
        currentIndex: _selectedIndex.clamp(0, pages.length - 1),
        onTap: _onItemTapped,
        items: [
          _NavItem(AppIcons.home, AppIcons.homeSelected, l10n.home),
          _NavItem(AppIcons.expenses,
              AppIcons.expensesSelected, l10n.expenses),
          _NavItem(AppIcons.debts, AppIcons.debts,
              l10n.debtsAndReceivables),
          _NavItem(specializedIcon, specializedSelectedIcon, specializedLabel),
          _NavItem(AppIcons.profile, AppIcons.profileSelected,
              l10n.profile),
        ],
      ),
    );
  }
}

class _NavItem {
  const _NavItem(this.icon, this.selectedIcon, this.label);

  final IconData icon;
  final IconData selectedIcon;
  final String label;
}

/// Barre d'onglets du bas : filet supérieur, pas d'ombre ni de pastille
/// Material. L'onglet actif se distingue par l'icône pleine, la couleur
/// d'accent et un court trait au-dessus de l'icône.
class _BottomNav extends StatelessWidget {
  const _BottomNav({
    required this.items,
    required this.currentIndex,
    required this.onTap,
  });

  final List<_NavItem> items;
  final int currentIndex;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 60,
          child: Row(
            children: [
              for (var i = 0; i < items.length; i++)
                Expanded(
                  child: _NavButton(
                    item: items[i],
                    selected: i == currentIndex,
                    onTap: () => onTap(i),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final _NavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color = selected ? scheme.primary : scheme.onSurfaceVariant;
    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: Column(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOut,
              height: 2,
              width: selected ? 24 : 0,
              decoration: BoxDecoration(
                color: scheme.primary,
                borderRadius: BorderRadius.circular(1),
              ),
            ),
            const Spacer(),
            Icon(selected ? item.selectedIcon : item.icon,
                size: 24, color: color),
            const SizedBox(height: 3),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              // La barre a une hauteur fixe : le libellé suit la taille de
              // police système jusqu'à ×1,3, et un libellé trop long pour sa
              // case (« Debts & Receivables ») rétrécit au lieu d'être coupé.
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.3,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    item.label,
                    maxLines: 1,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontSize: 11,
                      letterSpacing: 0,
                      fontWeight:
                          selected ? FontWeight.w600 : FontWeight.w500,
                      color: color,
                    ),
                  ),
                ),
              ),
            ),
            const Spacer(),
          ],
        ),
      ),
    );
  }
}
