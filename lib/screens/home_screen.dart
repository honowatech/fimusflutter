import 'dart:async';
import 'package:flutter/material.dart';
import 'package:monitrack/l10n/app_localizations.dart';
import 'main_screen.dart';
import 'expense_screen.dart';
import 'add_expense_screen.dart';
import 'add_debt_operation_screen.dart';
import 'debt_screen.dart';
import 'package:provider/provider.dart';
import '../config/platform_capabilities.dart';
import '../providers/auth_provider.dart';
import '../providers/profile_provider.dart';
import '../models/announcement.dart';
import '../services/announcement_service.dart';
import '../utils/api_config.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import '../widgets/add_account_bottom_sheet.dart';
import '../widgets/app_feedback.dart';
import '../widgets/weekly_summary_band.dart';
import '../services/notification_permission_service.dart';
import '../widgets/battery_optimization_banner.dart';
import '../utils/app_theme.dart';
import '../widgets/app_icons.dart';
import '../widgets/section_header.dart';
import '../widgets/skeleton.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  static final GlobalKey<AnnouncementCarouselState> _carouselKey = GlobalKey<AnnouncementCarouselState>();

  Future<void> _handleRefresh(BuildContext context) async {
    await Future.wait([
      context.read<AuthProvider>().syncNow(context),
      _carouselKey.currentState?.fetchAnnouncementConfig(isRefresh: true) ?? Future.value(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    // Même règle que le 4e onglet de `MainScreen` : l'action rapide doit
    // annoncer l'écran qu'elle ouvre.
    final (hasProducts, hasStaff) = context.select<ProfileProvider, (bool, bool)>(
        (p) => (p.profile.hasProducts, p.profile.hasStaff));
    // Sans USSD (web), les profils Personnel et Kiosque n'ont pas d'écran
    // spécialisé : la tuile disparaît avec l'onglet.
    final (String, IconData)? specialized = hasProducts
        ? (l10n.navProducts, AppIcons.productsSelected)
        : hasStaff
            ? (l10n.navStaff, AppIcons.badge)
            : PlatformCapabilities.of(context).canDialUssd
                ? (l10n.ussdMenu, AppIcons.ussd)
                : null;

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () => _handleRefresh(context),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Consumer<NotificationPermissionService>(
                builder: (context, permService, child) {
                  // Web : aucune notification possible, « Activer » serait
                  // sans effet.
                  if (!permService.isDenied ||
                      !PlatformCapabilities.of(context).supportsNotifications) {
                    return const SizedBox.shrink();
                  }
                  return Container(
                    margin: const EdgeInsets.only(bottom: AppSpacing.lg),
                    padding: const EdgeInsets.all(AppSpacing.md),
                    // Bandeau d'avertissement (permission notifications) :
                    // famille `warning*`, lisible en clair comme en sombre.
                    decoration: BoxDecoration(
                      color: theme.colorScheme.warningContainer,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: Border.all(color: theme.colorScheme.warningOutline),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          AppIcons.warning,
                          color: theme.colorScheme.warning,
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Text(
                            l10n.enableNotificationsPrompt,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onWarningContainer,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () async {
                            // Refus définitif : le système ne réaffichera plus
                            // la boîte de dialogue, seul le passage par les
                            // réglages de l'app peut débloquer la situation.
                            if (permService.isPermanentlyDenied) {
                              await permService.openSettings();
                              return;
                            }
                            await permService.requestPermission();
                            if (!context.mounted) return;
                            if (permService.isPermanentlyDenied) {
                              showAppToast(
                                context,
                                l10n.notificationPermissionSettingsHint,
                                actionLabel: l10n.notificationPermissionOpenSettings,
                                onAction: permService.openSettings,
                              );
                            }
                          },
                          child: Text(
                            permService.isPermanentlyDenied
                                ? l10n.notificationPermissionOpenSettings
                                : l10n.activate,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
              const BatteryOptimizationBanner(),
              // Carte de tête : solde net et totaux des 7 derniers jours.
              const WeeklySummaryBand(),
              // Accès direct : deux rangées de trois tuiles plates. Les
              // teintes viennent des rôles du thème (entrée, sortie, emprunt,
              // prêt), l'accent pour le reste.
              SectionHeader(l10n.recentOperations),
              _actionRow(
                [
                  Expanded(
                    child: _buildActionCard(
                      context,
                      title: l10n.addIncomeAction,
                      icon: AppIcons.money,
                      // Vert de marque des montants positifs.
                      iconColor: theme.colorScheme.income,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const AddExpenseScreen(isIncome: true),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: _buildActionCard(
                      context,
                      title: l10n.addBorrowAction,
                      icon: AppIcons.download,
                      iconColor: theme.colorScheme.warning,
                      onTap: () async {
                        final result = await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const AddDebtOperationScreen(initialIsIncome: true),
                          ),
                        );
                        if (result == true) {
                          MainScreen.of(context)?.setSelectedIndex(2);
                          DebtScreen.globalKey.currentState?.switchToHistoryTab();
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: _buildActionCard(
                      context,
                      title: l10n.addAccountAction,
                      icon: AppIcons.expensesSelected,
                      iconColor: theme.colorScheme.primary,
                      onTap: () {
                        AddAccountBottomSheet.show(context, onSuccess: () {
                          // Redirect to Accounts tab
                          MainScreen.of(context)?.setSelectedIndex(1); // 1 is ExpenseScreen
                          ExpenseScreen.navigateToTab(2); // 2 is Accounts tab
                        });
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              _actionRow(
                [
                  if (specialized case (final label, final icon)) ...[
                    Expanded(
                      child: _buildActionCard(
                        context,
                        title: label,
                        icon: icon,
                        iconColor: theme.colorScheme.primary,
                        onTap: () {
                          MainScreen.of(context)?.setSelectedIndex(3);
                        },
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                  ],
                  Expanded(
                    child: _buildActionCard(
                      context,
                      title: l10n.addExpenseAction,
                      icon: AppIcons.moneyOff,
                      // Rouge de marque des montants négatifs.
                      iconColor: theme.colorScheme.expense,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const AddExpenseScreen(isIncome: false),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: _buildActionCard(
                      context,
                      title: l10n.addLendAction,
                      icon: AppIcons.upload,
                      iconColor: theme.colorScheme.info,
                      onTap: () async {
                        final result = await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const AddDebtOperationScreen(initialIsIncome: false),
                          ),
                        );
                        if (result == true) {
                          MainScreen.of(context)?.setSelectedIndex(2);
                          DebtScreen.globalKey.currentState?.switchToHistoryTab();
                        }
                      },
                    ),
                  ),
                ],
              ),

              // Annonces
              SectionHeader(
                l10n.announcements,
                padding: const EdgeInsets.only(
                  top: AppSpacing.xl,
                  bottom: AppSpacing.sm,
                ),
              ),
              AnnouncementCarousel(key: _carouselKey),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActionCard(
    BuildContext context, {
    required String title,
    required IconData icon,
    required Color iconColor,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    // Tuile plate : fond de carte, filet `outlineVariant`, aucune ombre. La
    // couleur ne porte plus que la pastille d'icône.
    return Material(
      color: scheme.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            vertical: AppSpacing.md,
            horizontal: AppSpacing.sm,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Icon(icon, color: iconColor, size: 20),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                title,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: scheme.onSurface,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Rangée d'actions rapides : les tuiles prennent toutes la hauteur de la
  /// plus haute (libellé sur deux lignes), pour que la grille reste alignée.
  Widget _actionRow(List<Widget> children) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }
}

class AnnouncementCarousel extends StatefulWidget {
  const AnnouncementCarousel({super.key});

  @override
  State<AnnouncementCarousel> createState() => AnnouncementCarouselState();
}

class AnnouncementCarouselState extends State<AnnouncementCarousel> {
  final PageController _pageController = PageController();
  int _currentPage = 0;
  Timer? _timer;
  Timer? _refreshTimer;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;

  AnnouncementConfig? _config;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadInitialData();

    // Listen for connectivity changes
    _connectivitySubscription = Connectivity().onConnectivityChanged.listen((List<ConnectivityResult> results) {
      if (!results.contains(ConnectivityResult.none)) {
        fetchAnnouncementConfig(isRefresh: true);
      }
    });

    // Refresh periodically (e.g. every 5 minutes)
    _refreshTimer = Timer.periodic(const Duration(minutes: 5), (_) {
      fetchAnnouncementConfig(isRefresh: true);
    });
  }

  Future<void> _loadInitialData() async {
    final cached = await AnnouncementService().getCachedAnnouncementConfig();
    if (mounted && cached != null) {
      setState(() {
        _config = cached;
        _isLoading = false;
      });
      _startTimer();
    }
    fetchAnnouncementConfig(isRefresh: cached != null);
  }

  Future<void> fetchAnnouncementConfig({bool isRefresh = false}) async {
    try {
      final config = await AnnouncementService().getAnnouncementConfig();
      if (mounted) {
        setState(() {
          _config = config;
          _isLoading = false;
        });
        _startTimer();
      }
    } catch (e) {
      if (mounted && !isRefresh) {
        setState(() {
          _isLoading = false;
        });
      }
      debugPrint('Error fetching announcements: $e');
      // If error, start timer with default slides count (3)
      if (!isRefresh && _config == null) {
        _startTimer();
      }
    }
  }

  void _startTimer() {
    _timer?.cancel();
    final slidesCount = _config?.slides.length ?? 3; // Fallback to 3 if config is null
    if (slidesCount <= 1) return;

    final durationSeconds = _config?.slideDuration ?? 4; // Fallback to 4 if config is null
    _timer = Timer.periodic(Duration(seconds: durationSeconds), (timer) {
      if (_pageController.hasClients) {
        int nextPage = _currentPage + 1;
        if (nextPage >= slidesCount) {
          nextPage = 0;
        }
        _pageController.animateToPage(
          nextPage,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeInOut,
        );
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _refreshTimer?.cancel();
    _connectivitySubscription?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  /// Visuel de repli d'une annonce sans image (ou dont l'image ne charge
  /// pas) : aplat d'accent du thème, lisible en clair comme en sombre.
  Widget _fallbackVisual(ColorScheme scheme) {
    return ColoredBox(
      color: scheme.primaryContainer,
      child: Center(
        child: Icon(
          AppIcons.announcement,
          size: 48,
          color: scheme.onPrimaryContainer,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    if (_isLoading) {
      // Bloc d'attente à la taille de la carte : la page ne saute pas à
      // l'arrivée des annonces.
      return const SizedBox(
        height: 220,
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
          child: Skeleton(
            width: double.infinity,
            height: double.infinity,
            radius: AppRadius.lg,
          ),
        ),
      );
    }

    final List<AnnouncementSlide> slides = _config?.slides ?? [
      if (PlatformCapabilities.of(context).canDialUssd) ...[
        AnnouncementSlide(text: l10n.announcementFallback1),
        AnnouncementSlide(text: l10n.announcementFallback2),
      ],
      AnnouncementSlide(text: l10n.announcementFallback3),
    ];

    if (slides.isEmpty) {
      return const SizedBox.shrink(); // Hide the carousel if no slides configured
    }

    return Column(
      children: [
        SizedBox(
          height: 220,
          child: PageView.builder(
            controller: _pageController,
            onPageChanged: (int page) {
              setState(() {
                _currentPage = page;
              });
            },
            itemCount: slides.length,
            itemBuilder: (context, index) {
              final slide = slides[index];
              // Carte du thème : rayon `lg`, filet, aucune ombre.
              return Card(
                margin: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xs,
                  vertical: AppSpacing.sm,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: (slide.imagePath != null && slide.imagePath!.isNotEmpty)
                          ? Image.network(
                              '${ApiConfig.storageUrl}/${slide.imagePath}',
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) =>
                                  _fallbackVisual(theme.colorScheme),
                            )
                          : _fallbackVisual(theme.colorScheme),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Text(
                        slide.text,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(
            slides.length,
            (index) => AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              margin: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
              width: _currentPage == index ? AppSpacing.xl : AppSpacing.sm,
              height: AppSpacing.sm,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.sm),
                color: _currentPage == index
                    ? theme.colorScheme.primary
                    : theme.colorScheme.primary.withValues(alpha: 0.3),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
