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
import '../config/platform_capabilities.dart';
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

  /// Nombre d'onglets au dernier rendu, voir [_keepProfileTabSelected].
  int? _tabCount;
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

  /// Sur web, changer de type de profil ajoute ou retire le 4e onglet, et le
  /// profil, toujours dernier, change de position. Le changement se fait depuis
  /// cet onglet : on y reste, au lieu de glisser sur l'écran voisin.
  ///
  /// La position est corrigée avant la mise en page : pas d'image intermédiaire
  /// et pas de `onPageChanged`.
  void _keepProfileTabSelected(int count) {
    final previous = _tabCount;
    _tabCount = count;
    if (previous == null || previous == count) return;
    if (_selectedIndex != previous - 1) return;
    _selectedIndex = count - 1;
    if (_pageController.hasClients) {
      final position = _pageController.position;
      position.correctPixels(_selectedIndex * position.viewportDimension);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final profileProvider = Provider.of<ProfileProvider>(context);
    final profile = profileProvider.profile;

    // 4e onglet selon le profil. Sans USSD (web), les profils Personnel et
    // Kiosque n'en ont pas : ils passent directement au profil.
    final _MainTab? specializedTab;
    if (profile.hasProducts) {
      specializedTab = _MainTab(
        icon: AppIcons.products,
        selectedIcon: AppIcons.productsSelected,
        label: l10n.navProducts,
        page: ProductsScreen(key: ProductsScreen.globalKey),
        onAdd: () => ProductsScreen.globalKey.currentState?.handleFabPress(),
      );
    } else if (profile.hasStaff) {
      specializedTab = _MainTab(
        icon: AppIcons.badge,
        selectedIcon: AppIcons.badge,
        label: l10n.navStaff,
        page: StaffScreen(key: StaffScreen.globalKey),
        onAdd: () => StaffScreen.globalKey.currentState?.handleFabPress(),
      );
    } else if (PlatformCapabilities.of(context).canDialUssd) {
      specializedTab = _MainTab(
        icon: AppIcons.ussd,
        selectedIcon: AppIcons.ussd,
        label: l10n.ussdMenu,
        page: UssdScreen(key: UssdScreen.globalKey),
        onAdd: () => UssdScreen.globalKey.currentState?.handleFabPress(),
      );
    } else {
      specializedTab = null;
    }

    final tabs = [
      _MainTab(
        icon: AppIcons.home,
        selectedIcon: AppIcons.homeSelected,
        label: l10n.home,
        page: const HomeScreen(),
      ),
      _MainTab(
        icon: AppIcons.expenses,
        selectedIcon: AppIcons.expensesSelected,
        label: l10n.expenses,
        page: ExpenseScreen(),
        onAdd: () => ExpenseScreen.globalKey.currentState?.handleFabPress(),
      ),
      _MainTab(
        icon: AppIcons.debts,
        selectedIcon: AppIcons.debts,
        label: l10n.debtsAndReceivables,
        page: DebtScreen(),
        onAdd: () => DebtScreen.globalKey.currentState?.handleFabPress(),
      ),
      ?specializedTab,
      _MainTab(
        icon: AppIcons.profile,
        selectedIcon: AppIcons.profileSelected,
        label: l10n.profile,
        // Clé stable : l'écran garde son état quand sa position change.
        page: const ProfileScreen(key: ValueKey('profile_tab')),
      ),
    ];
    _keepProfileTabSelected(tabs.length);

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final currentTab = tabs[_selectedIndex.clamp(0, tabs.length - 1)];
    final onAdd = currentTab.onAdd;

    return Scaffold(
      // En-tête à plat, sur le fond de page : grand titre de l'onglet à
      // gauche, actions à droite. L'ancien bouton flottant « + » devient une
      // action d'en-tête, visible sur les onglets qui créent quelque chose.
      appBar: AppBar(
        toolbarHeight: 64,
        titleSpacing: AppSpacing.lg,
        title: Text(
          currentTab.label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
          ),
        ),
        actions: [
          if (onAdd != null)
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
        children: [for (final tab in tabs) tab.page],
      ),
      bottomNavigationBar: _BottomNav(
        currentIndex: _selectedIndex.clamp(0, tabs.length - 1),
        onTap: _onItemTapped,
        items: tabs,
      ),
    );
  }
}

/// Un onglet : sa case dans la barre du bas, sa page et, s'il crée quelque
/// chose, l'action « Ajouter » de l'en-tête.
class _MainTab {
  const _MainTab({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.page,
    this.onAdd,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final Widget page;
  final VoidCallback? onAdd;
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

  final List<_MainTab> items;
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

  final _MainTab item;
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
