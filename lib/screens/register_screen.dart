import 'package:flutter/material.dart';
import 'package:monitrack/l10n/app_localizations.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/account_type.dart';
import '../providers/auth_provider.dart';
import '../utils/account_type_ui.dart';
import '../utils/app_theme.dart';
import '../widgets/app_feedback.dart';
import '../widgets/app_icons.dart';
import '../widgets/section_header.dart';
import '../widgets/submit_on_enter.dart';
import '../widgets/app_tappable.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _pseudoController = TextEditingController();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _isLoading = false;
  bool _obscurePassword = true;

  int? _selectedCountryId;
  AccountType _selectedType = AccountType.particulier;

  @override
  void initState() {
    super.initState();
    _loadCountryFromPrefs();
  }

  Future<void> _loadCountryFromPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _selectedCountryId = prefs.getInt('selected_country_id');
      final savedType = prefs.getString('selected_profile_type');
      if (savedType != null) {
        _selectedType = AccountType.fromString(savedType);
      }
    });
  }

  Future<void> _register() async {
    final l10n = AppLocalizations.of(context)!;
    if (!_formKey.currentState!.validate()) return;
    if (_selectedCountryId == null) {
      showAppToast(context, l10n.pleaseSelectCountry);
      return;
    }

    setState(() => _isLoading = true);

    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      await authProvider.register(
        context,
        name: _nameController.text.trim(),
        email: _emailController.text.trim(),
        password: _passwordController.text,
        countryId: _selectedCountryId!,
        type: _selectedType.key,
        pseudo: _pseudoController.text.trim(),
      );
      if (mounted) {
        showAppToast(
          context,
          l10n.registerSuccessEmailSent,
          kind: AppToastKind.success,
          duration: const Duration(seconds: 5),
        );
        // `_AuthGate` (racine) affiche déjà l'accueil sous cet écran.
        Navigator.popUntil(context, (route) => route.isFirst);
      }
    } catch (e) {
      // Détail technique gardé dans les logs, message générique à l'écran.
      debugPrint('RegisterScreen._register a échoué : $e');
      if (mounted) {
        showAppToast(
          context,
          l10n.genericErrorRetry,
          kind: AppToastKind.error,
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // Entrée dans un champ valide le formulaire, comme son bouton principal.
  @override
  Widget build(BuildContext context) => SubmitOnEnter(
        onSubmit: _isLoading ? null : _register,
        child: _buildForm(context),
      );

  Widget _buildForm(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return Scaffold(
      // Barre du thème (plate, sur le fond de page), sans style local.
      appBar: AppBar(
        title: Text(l10n.createAccount),
      ),
      // Gabarit des écrans d'entrée : fond de page neutre et contenu centré,
      // limité à `_maxContentWidth` (utile sur le web).
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Center(
            child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _maxContentWidth),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l10n.onboardingWelcome,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    l10n.registerSubtitle,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xxl),

                  // Pseudo
                  TextFormField(
                    controller: _pseudoController,
                    decoration: InputDecoration(
                      labelText: l10n.username,
                      prefixIcon: Icon(AppIcons.at),
                    ),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return l10n.pseudoRequired;
                      final val = v.trim();
                      if (val.length < 3 || val.length > 15) return l10n.pseudoLength;
                      if (!RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(val)) return l10n.pseudoFormat;
                      return null;
                    },
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    l10n.uniqueIdentifierDesc,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),

                  // Name
                  TextFormField(
                    controller: _nameController,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                      labelText: l10n.fullName,
                      prefixIcon: Icon(AppIcons.profile),
                    ),
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? l10n.required : null,
                  ),
                  const SizedBox(height: AppSpacing.lg),

                  // Email
                  TextFormField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: InputDecoration(
                      labelText: l10n.email,
                      prefixIcon: Icon(AppIcons.email),
                    ),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return l10n.required;
                      if (!v.contains('@')) return l10n.pleaseEnterValidEmail;
                      return null;
                    },
                  ),
                  const SizedBox(height: AppSpacing.lg),

                  // Password
                  TextFormField(
                    controller: _passwordController,
                    obscureText: _obscurePassword,
                    decoration: InputDecoration(
                      labelText: l10n.password,
                      prefixIcon: const Icon(AppIcons.lock),
                      suffixIcon: IconButton(
                        tooltip: _obscurePassword ? l10n.showPassword : l10n.hidePassword,
                        icon: Icon(_obscurePassword
                            ? AppIcons.hidden
                            : AppIcons.visible),
                        onPressed: () => setState(
                            () => _obscurePassword = !_obscurePassword),
                      ),
                    ),
                    validator: (v) {
                      if (v == null || v.isEmpty) return l10n.required;
                      // Mêmes règles que le serveur
                      // (`Password::min(8)->mixedCase()->numbers()`) et que
                      // l'écran de réinitialisation : sans elles, un mot de
                      // passe accepté ici était rejeté en 422 à l'envoi.
                      if (v.length < 8) return l10n.min8Chars;
                      if (!RegExp(r'[a-z]').hasMatch(v) ||
                          !RegExp(r'[A-Z]').hasMatch(v)) {
                        return l10n.passwordNeedsMixedCase;
                      }
                      if (!RegExp(r'[0-9]').hasMatch(v)) {
                        return l10n.passwordNeedsDigit;
                      }
                      return null;
                    },
                  ),

                  // User type
                  SectionHeader(l10n.accountType),
                  // Les quatre types de l'onboarding, sur deux lignes.
                  for (final pair in const [
                    [AccountType.particulier, AccountType.petitCommerce],
                    [AccountType.entreprise, AccountType.kiosque],
                  ])
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.md),
                      child: Row(
                        children: [
                          for (final type in pair) ...[
                            if (type != pair.first)
                              const SizedBox(width: AppSpacing.md),
                            Expanded(
                              child: _TypeCard(
                                icon: type.icon,
                                label: type.localizedLabel(l10n),
                                description: type.localizedDescription(l10n),
                                isSelected: _selectedType == type,
                                onTap: () =>
                                    setState(() => _selectedType = type),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  // Les cartes portent déjà `AppSpacing.md` en dessous.
                  const SizedBox(height: AppSpacing.md),

                  // Register Button
                  ElevatedButton(
                    onPressed: _isLoading ? null : _register,
                    child: _isLoading
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            // Bouton désactivé pendant l'envoi : la roue garde
                            // la couleur du thème, lisible sur son fond.
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(l10n.registerAccountAction),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text.rich(
                      TextSpan(
                        text: l10n.haveAccountQuestion,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        children: [
                          TextSpan(
                            text: l10n.login,
                            style: TextStyle(
                              color: theme.colorScheme.primary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Largeur maximale du contenu des écrans d'entrée (bienvenue, connexion,
/// inscription…) : au-delà, la colonne reste centrée.
const double _maxContentWidth = 440;

class _TypeCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String description;
  final bool isSelected;
  final VoidCallback onTap;

  const _TypeCard({
    required this.icon,
    required this.label,
    required this.description,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    // Carte à filet, sans ombre : la sélection se lit au filet d'accent et au
    // fond `primaryContainer` (même dessin que les cartes de l'onboarding).
    return Semantics(
      button: true,
      selected: isSelected,
      child: AppTappable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(
            vertical: AppSpacing.lg,
            horizontal: AppSpacing.sm,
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
                size: 28,
                color: isSelected ? scheme.primary : scheme.onSurfaceVariant,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                label,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleSmall?.copyWith(
                  color: isSelected
                      ? scheme.onPrimaryContainer
                      : scheme.onSurface,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                description,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
