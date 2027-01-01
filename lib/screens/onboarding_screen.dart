import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/platform_capabilities.dart';
import '../l10n/app_localizations.dart';
import '../providers/locale_provider.dart';
import '../services/auth_service.dart';
import '../services/notification_permission_service.dart';
import '../services/notification_service.dart';
import '../widgets/app_feedback.dart';
import '../widgets/searchable_country_dropdown.dart';
import '../widgets/skeleton.dart';
import '../utils/app_theme.dart';
import '../widgets/app_icons.dart';
import '../widgets/app_tappable.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  final _authService = AuthService();
  
  int _currentStep = 0;
  bool _isLoadingCountries = true;
  List<Map<String, dynamic>> _countries = [];
  int? _selectedCountryId;
  String _selectedProfileType = 'particulier';
  bool _isRequestingNotification = false;
  bool _notificationHandled = false;
  bool _notificationGranted = false;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _fetchCountries();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _fetchCountries() async {
    try {
      final countries = await _authService.getCountries();
      setState(() {
        _countries = List<Map<String, dynamic>>.from(countries);
        _isLoadingCountries = false;
      });
    } catch (e) {
      // Détail technique gardé dans les logs, message générique à l'écran.
      debugPrint('OnboardingScreen: chargement des pays impossible : $e');
      setState(() => _isLoadingCountries = false);
      if (mounted) {
        final l10n = AppLocalizations.of(context)!;
        showAppToast(
          context,
          l10n.genericErrorRetry,
          kind: AppToastKind.warning,
        );
      }
    }
  }

  void _nextPage() {
    if (_currentStep < 3) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeInOut,
      );
    }
  }

  void _previousPage() {
    if (_currentStep > 0) {
      _pageController.previousPage(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeInOut,
      );
    }
  }

  Future<void> _requestNotificationPermission() async {
    setState(() => _isRequestingNotification = true);
    var granted = false;
    try {
      final settings = await NotificationService().requestPermission();
      granted = settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional;
    } catch (e) {
      debugPrint("Error requesting notification permission in onboarding: $e");
    } finally {
      if (mounted) {
        context.read<NotificationPermissionService>().applyStatus(granted);
        setState(() {
          _isRequestingNotification = false;
          _notificationHandled = true;
          _notificationGranted = granted;
        });

        if (granted) {
          Future.delayed(const Duration(milliseconds: 800), () {
            if (mounted && _currentStep == 2) {
              _nextPage();
            }
          });
        }
      }
    }
  }

  Future<void> _finishOnboarding() async {
    if (_selectedCountryId == null) {
      showAppToast(context, AppLocalizations.of(context)!.fieldRequired);
      return;
    }

    setState(() => _isSaving = true);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('has_seen_onboarding', true);
    await prefs.setInt('selected_country_id', _selectedCountryId!);
    await prefs.setString('selected_profile_type', _selectedProfileType);

    if (mounted) {
      // Retour à la racine (`_AuthGate`), et non à un LoginScreen isolé : c'est
      // elle qui affiche l'accueil dès que la connexion aboutit.
      Navigator.pushReplacementNamed(context, Navigator.defaultRouteName);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;
    final localeProvider = Provider.of<LocaleProvider>(context);

    return Scaffold(
      // Gabarit des écrans d'entrée : fond de page neutre du thème et contenu
      // centré, limité à `_maxContentWidth` (utile sur le web).
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _maxContentWidth),
          child: Column(
            children: [
              // Header avec Logo et Bouton Retour
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.md,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _currentStep > 0
                        ? IconButton(
                            icon: const Icon(AppIcons.back),
                            onPressed: _previousPage,
                            tooltip: l10n.back,
                          )
                        : const SizedBox(width: 48),
                    Image.asset(
                      'assets/images/logo.png',
                      height: 48,
                    ),
                    const SizedBox(width: 48),
                  ],
                ),
              ),

              // Barre d'indicateur de progression (4 ÉTAPES)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xl,
                  vertical: AppSpacing.sm,
                ),
                child: Column(
                  children: [
                    Row(
                      children: List.generate(4, (index) {
                        final isCompleted = index < _currentStep;
                        final isCurrent = index == _currentStep;
                        return Expanded(
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 300),
                            height: 4,
                            margin: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.xs / 2,
                            ),
                            decoration: BoxDecoration(
                              color: isCurrent
                                  ? theme.colorScheme.primary
                                  : isCompleted
                                      ? theme.colorScheme.primary.withValues(alpha: 0.4)
                                      : theme.colorScheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(AppRadius.sm),
                            ),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      l10n.onboardingStepProgress(_currentStep + 1, 4),
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),

              // Contenu principal dans PageView
              Expanded(
                child: PageView(
                  controller: _pageController,
                  physics: const NeverScrollableScrollPhysics(),
                  onPageChanged: (page) => setState(() => _currentStep = page),
                  children: [
                    // PAGE 0: CHOIX DE LA LANGUE
                    _buildLanguageStep(context, theme, l10n, localeProvider),

                    // PAGE 1: SÉLECTION DU PAYS
                    _buildCountryStep(context, theme, l10n),

                    // PAGE 2: CONFIRMATION DÉDIÉE DES NOTIFICATIONS (Juste après le pays !)
                    _buildNotificationStep(context, theme, l10n),

                    // PAGE 3: CHOIX DU PROFIL & FINALISATION
                    _buildProfileStep(context, theme, l10n),
                  ],
                ),
              ),
            ],
          ),
          ),
        ),
      ),
    );
  }

  /// Titre et texte d'aide d'une étape : mêmes styles et mêmes espacements
  /// que sur les écrans de connexion et d'inscription.
  List<Widget> _stepHeader(ThemeData theme, String title, String subtitle) {
    return [
      const SizedBox(height: AppSpacing.lg),
      Text(
        title,
        textAlign: TextAlign.center,
        style: theme.textTheme.headlineSmall,
      ),
      const SizedBox(height: AppSpacing.sm),
      Text(
        subtitle,
        textAlign: TextAlign.center,
        style: theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
      const SizedBox(height: AppSpacing.xxl),
    ];
  }

  /// Libellé « Continuer » suivi de sa flèche, pour le bouton principal.
  Widget _continueLabel(AppLocalizations l10n) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(l10n.onboardingContinue),
        const SizedBox(width: AppSpacing.sm),
        const Icon(AppIcons.forward, size: 18),
      ],
    );
  }

  // --------------------------------------------------------------------------
  // PAGE 0 : Choix de la Langue
  // --------------------------------------------------------------------------
  Widget _buildLanguageStep(
    BuildContext context,
    ThemeData theme,
    AppLocalizations l10n,
    LocaleProvider localeProvider,
  ) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ..._stepHeader(theme, l10n.onboardingWelcome, l10n.onboardingStep1),
          Row(
            children: [
              Expanded(
                child: _OptionCard(
                  title: l10n.french,
                  subtitle: l10n.officialLanguage,
                  icon: AppIcons.language,
                  isSelected: localeProvider.locale.languageCode == 'fr',
                  onTap: () => localeProvider.setLocale(const Locale('fr')),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: _OptionCard(
                  title: l10n.english,
                  subtitle: l10n.defaultLanguage,
                  icon: AppIcons.language,
                  isSelected: localeProvider.locale.languageCode == 'en',
                  onTap: () => localeProvider.setLocale(const Locale('en')),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          ElevatedButton(
            onPressed: _nextPage,
            child: _continueLabel(l10n),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------------------------------
  // PAGE 1 : Sélection du Pays
  // --------------------------------------------------------------------------
  Widget _buildCountryStep(
    BuildContext context,
    ThemeData theme,
    AppLocalizations l10n,
  ) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ..._stepHeader(
            theme,
            l10n.onboardingStep2,
            PlatformCapabilities.of(context).canDialUssd
                ? l10n.onboardingCountryHint
                : l10n.onboardingCountryHintNoUssd,
          ),
          _isLoadingCountries
              // Bloc à la taille du champ : la page ne saute pas à l'arrivée
              // de la liste des pays.
              ? const Skeleton(height: 56, radius: AppRadius.md)
              : SearchableCountryDropdown<int>(
                  countries: _countries,
                  initialValue: _selectedCountryId,
                  labelBuilder: (country) => country['name'] as String? ?? '',
                  valueBuilder: (country) => country['id'] as int,
                  decoration: const InputDecoration(
                    prefixIcon: Icon(AppIcons.flag),
                  ),
                  hint: l10n.country,
                  onChanged: (v) => setState(() => _selectedCountryId = v),
                ),
          const SizedBox(height: AppSpacing.xl),
          ElevatedButton(
            onPressed: _selectedCountryId == null ? null : _nextPage,
            child: _continueLabel(l10n),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------------------------------
  // PAGE 2 : ÉCRAN DÉDIÉ CONFIRMATION DES NOTIFICATIONS (Juste après le Pays !)
  // Design soigné et UX optimisée pour favoriser la validation par l'utilisateur
  // --------------------------------------------------------------------------
  Widget _buildNotificationStep(
    BuildContext context,
    ThemeData theme,
    AppLocalizations l10n,
  ) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Pastille de la cloche : aplat `primaryContainer`, sans dégradé ni
          // ombre.
          Center(
            child: Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: theme.colorScheme.primaryContainer,
              ),
              child: Icon(
                AppIcons.notificationsActive,
                color: theme.colorScheme.primary,
                size: 32,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xl),

          // Titre principal clair & lisible
          Text(
            l10n.onboardingNotifHeader,
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall,
          ),
          const SizedBox(height: AppSpacing.sm),

          // Sous-titre expliquant la valeur ajoutée
          Text(
            l10n.onboardingNotifSub,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.xl),

          // Avantages clés (Checklist de bénéfices UX)
          _BenefitTile(
            icon: AppIcons.alarmOn,
            iconColor: theme.colorScheme.warning,
            title: l10n.onboardingNotifBenefit1Title,
            description: l10n.onboardingNotifBenefit1Desc,
          ),
          const SizedBox(height: AppSpacing.md),
          _BenefitTile(
            icon: AppIcons.teamSelected,
            iconColor: theme.colorScheme.info,
            title: l10n.onboardingNotifBenefit2Title,
            description: l10n.onboardingNotifBenefit2Desc,
          ),
          const SizedBox(height: AppSpacing.xl),

          // Action principale (Autoriser) — le succès n'est affiché que si
          // le système a réellement accordé la permission.
          _notificationHandled && _notificationGranted
              ? _StatusBanner(
                  icon: AppIcons.successFilled,
                  message: l10n.onboardingNotificationsEnabled,
                  background:
                      theme.colorScheme.success.withValues(alpha: 0.12),
                  foreground: theme.colorScheme.success,
                  border: theme.colorScheme.success.withValues(alpha: 0.4),
                )
              : _notificationHandled && !_notificationGranted
              ? _StatusBanner(
                  icon: AppIcons.notificationsOff,
                  message: l10n.onboardingNotificationsDenied,
                  background: theme.colorScheme.warningContainer,
                  foreground: theme.colorScheme.onWarningContainer,
                  border: theme.colorScheme.warningOutline,
                )
              : ElevatedButton.icon(
                  onPressed: _isRequestingNotification ? null : _requestNotificationPermission,
                  icon: _isRequestingNotification
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          // Bouton désactivé pendant la demande : la roue
                          // garde la couleur du thème, lisible sur son fond.
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(AppIcons.notificationsActive, size: 20),
                  label: Text(l10n.onboardingEnableNotifications),
                ),
          const SizedBox(height: AppSpacing.sm),

          // Option secondaire (Plus tard / Continuer)
          TextButton(
            onPressed: _nextPage,
            child: Text(
              _notificationHandled ? l10n.onboardingContinue : l10n.onboardingSkip,
            ),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------------------------------
  // PAGE 3 : Choix du Profil & Finalisation
  // --------------------------------------------------------------------------
  Widget _buildProfileStep(
    BuildContext context,
    ThemeData theme,
    AppLocalizations l10n,
  ) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ..._stepHeader(
            theme,
            l10n.onboardingStep3,
            l10n.onboardingProfileTypeHint,
          ),
          Row(
            children: [
              Expanded(
                child: _OptionCard(
                  title: l10n.profileTypePersonal,
                  subtitle: l10n.personalManagement,
                  icon: AppIcons.profile,
                  isSelected: _selectedProfileType == 'particulier',
                  onTap: () => setState(() => _selectedProfileType = 'particulier'),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: _OptionCard(
                  title: l10n.profileTypeSmallBusiness,
                  subtitle: l10n.profileTypeSmallBusinessDesc,
                  icon: AppIcons.products,
                  isSelected: _selectedProfileType == 'petit_commerce',
                  onTap: () => setState(() => _selectedProfileType = 'petit_commerce'),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: _OptionCard(
                  title: l10n.profileTypeCompany,
                  subtitle: l10n.profileTypeCompanyDesc,
                  icon: AppIcons.business,
                  isSelected: _selectedProfileType == 'entreprise',
                  onTap: () => setState(() => _selectedProfileType = 'entreprise'),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: _OptionCard(
                  title: l10n.profileTypeKiosk,
                  subtitle: l10n.profileTypeKioskDesc,
                  icon: AppIcons.pointOfSale,
                  isSelected: _selectedProfileType == 'kiosque',
                  onTap: () => setState(() => _selectedProfileType = 'kiosque'),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          ElevatedButton(
            onPressed: (_selectedCountryId == null || _isSaving) ? null : _finishOnboarding,
            child: _isSaving
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    // Bouton désactivé pendant l'enregistrement : la roue
                    // garde la couleur du thème, lisible sur son fond.
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(l10n.onboardingFinish),
          ),
        ],
      ),
    );
  }
}

/// Largeur maximale du contenu des écrans d'entrée (bienvenue, connexion,
/// inscription…) : au-delà, la colonne reste centrée.
const double _maxContentWidth = 440;

// --------------------------------------------------------------------------
// Cartouche d'état (notifications activées ou refusées)
// --------------------------------------------------------------------------
class _StatusBanner extends StatelessWidget {
  final IconData icon;
  final String message;
  final Color background;
  final Color foreground;
  final Color border;

  const _StatusBanner({
    required this.icon,
    required this.message,
    required this.background,
    required this.foreground,
    required this.border,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: border),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: foreground),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              message,
              style: theme.textTheme.titleSmall?.copyWith(color: foreground),
            ),
          ),
        ],
      ),
    );
  }
}

// --------------------------------------------------------------------------
// Composant Carte d'Avantage UX (Benefits Checklist)
// --------------------------------------------------------------------------
class _BenefitTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String description;

  const _BenefitTile({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.description,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Même dessin que `AppListRow` (pastille 40 px, titre, sous-titre), mais
    // sans troncature : ces textes d'explication doivent rester entiers.
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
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
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleSmall),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  description,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// --------------------------------------------------------------------------
// Composant Carte d'Option Sélectionnable
// --------------------------------------------------------------------------
class _OptionCard extends StatelessWidget {
  final String title;
  final String? subtitle;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  const _OptionCard({
    required this.title,
    this.subtitle,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    // Carte à filet, sans ombre : la sélection se lit au filet d'accent et au
    // fond `primaryContainer`.
    return Semantics(
      button: true,
      selected: isSelected,
      child: AppTappable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(
            vertical: AppSpacing.lg,
            horizontal: AppSpacing.md,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(
              color: isSelected ? scheme.primary : scheme.outlineVariant,
              width: isSelected ? 1.5 : 1,
            ),
            color: isSelected ? scheme.primaryContainer : scheme.surface,
          ),
          child: Column(
            children: [
              Icon(
                icon,
                color: isSelected ? scheme.primary : scheme.onSurfaceVariant,
                size: 28,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                title,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleSmall?.copyWith(
                  color: isSelected
                      ? scheme.onPrimaryContainer
                      : scheme.onSurface,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  subtitle!,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ]
            ],
          ),
        ),
      ),
    );
  }
}
