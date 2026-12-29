import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:monitrack/l10n/app_localizations.dart';
import '../providers/auth_provider.dart';
import '../services/auth_service.dart';
import '../utils/app_theme.dart';
import '../widgets/app_feedback.dart';
import '../widgets/app_icons.dart';
import '../widgets/app_pickers.dart';
import '../widgets/section_header.dart';
import '../widgets/skeleton.dart';

class CompleteProfileScreen extends StatefulWidget {
  const CompleteProfileScreen({super.key});

  @override
  State<CompleteProfileScreen> createState() => _CompleteProfileScreenState();
}

class _CompleteProfileScreenState extends State<CompleteProfileScreen> {
  final _pseudoController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  final _authService = AuthService();
  String selectedType = 'particulier';
  int? selectedCountryId;
  List<dynamic> _countries = [];
  bool isLoadingCountries = true;
  bool isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _fetchCountries();
  }

  Future<void> _fetchCountries() async {
    try {
      final countries = await _authService.getCountries();
      if (mounted) {
        setState(() {
          _countries = countries;
          isLoadingCountries = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          isLoadingCountries = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.completeProfileTitle),
        automaticallyImplyLeading: false,
        actions: [
          IconButton(
            tooltip: l10n.logout,
            icon: const Icon(AppIcons.logout),
            onPressed: () {
              context.read<AuthProvider>().logout(context: context);
            },
          ),
        ],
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
                Center(
                  child: Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: theme.colorScheme.primaryContainer,
                    ),
                    child: Icon(
                      AppIcons.avatar,
                      size: 32,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                Text(
                  l10n.completeProfileSubtitle,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                SectionHeader(l10n.accountType),
                // Les quatre types de compte, sur deux lignes.
                for (final pair in [
                  [
                    ('particulier', AppIcons.profileSelected, l10n.profileTypePersonal),
                    ('petit_commerce', AppIcons.products, l10n.profileTypeSmallBusinessShort),
                  ],
                  [
                    ('entreprise', AppIcons.business, l10n.profileTypeCompany),
                    ('kiosque', AppIcons.pointOfSale, l10n.profileTypeKiosk),
                  ],
                ])
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: Row(
                      children: [
                        for (final (key, icon, label) in pair) ...[
                          if (key != pair.first.$1)
                            const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: _TypeChoice(
                              icon: icon,
                              label: label,
                              isSelected: selectedType == key,
                              onTap: () => setState(() => selectedType = key),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                // Les cartes portent déjà `AppSpacing.sm` en dessous.
                SectionHeader(
                  l10n.countryOfResidence,
                  padding: const EdgeInsets.only(
                    top: AppSpacing.sm,
                    bottom: AppSpacing.sm,
                  ),
                ),
                isLoadingCountries
                    // Bloc à la taille du champ pendant le chargement.
                    ? const Skeleton(height: 56, radius: AppRadius.md)
                    : AppSelectField<int>(
                        value: selectedCountryId,
                        decoration: InputDecoration(
                          hintText: l10n.selectCountry,
                          prefixIcon: const Icon(AppIcons.flag),
                        ),
                        options: [
                          for (final country in _countries)
                            if (_countryId(country) case final id?)
                              AppSelectOption<int>(
                                value: id,
                                label: country is Map
                                    ? country['name']?.toString() ?? ''
                                    : country.toString(),
                              ),
                        ],
                        onChanged: (value) {
                          setState(() {
                            selectedCountryId = value;
                          });
                        },
                        validator: (value) {
                          if (value == null) {
                            return l10n.countryRequired;
                          }
                          return null;
                        },
                      ),
                SectionHeader(l10n.pseudo),
                TextFormField(
                  controller: _pseudoController,
                  decoration: InputDecoration(
                    hintText: l10n.pseudoExample,
                    prefixIcon: const Icon(AppIcons.at),
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return l10n.pseudoRequired;
                    }
                    if (value.length < 3 || value.length > 15) {
                      return l10n.pseudoLength;
                    }
                    if (!RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(value)) {
                      return l10n.pseudoFormat;
                    }
                    return null;
                  },
                ),
                const SizedBox(height: AppSpacing.xl),
                ElevatedButton(
                  onPressed: isSubmitting
                      ? null
                      : () async {
                          if (_formKey.currentState?.validate() == true && selectedCountryId != null) {
                            setState(() => isSubmitting = true);
                            try {
                              await context.read<AuthProvider>().completeProfile(
                                context,
                                pseudo: _pseudoController.text.trim(),
                                countryId: selectedCountryId!,
                                type: selectedType,
                              );
                            } catch (e) {
                              if (mounted) {
                                showAppToast(
                                  context,
                                  e.toString(),
                                  kind: AppToastKind.error,
                                );
                              }
                            } finally {
                              if (mounted) {
                                setState(() => isSubmitting = false);
                              }
                            }
                          }
                        },
                  child: isSubmitting
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          // Bouton désactivé pendant l'envoi : la roue garde
                          // la couleur du thème, lisible sur son fond.
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(l10n.finish),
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

  /// Identifiant d'un pays renvoyé par l'API (entier ou chaîne numérique) ;
  /// `null` si l'entrée est inexploitable, auquel cas elle n'est pas proposée.
  int? _countryId(dynamic country) {
    if (country is! Map) return null;
    final id = country['id'];
    return id is int ? id : int.tryParse(id?.toString() ?? '');
  }
}

/// Largeur maximale du contenu des écrans d'entrée (bienvenue, connexion,
/// inscription…) : au-delà, la colonne reste centrée.
const double _maxContentWidth = 440;

/// Carte de choix du type de compte : filet d'accent et fond
/// `primaryContainer` quand elle est sélectionnée.
class _TypeChoice extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _TypeChoice({
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Semantics(
      button: true,
      selected: isSelected,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(
            vertical: AppSpacing.md,
            horizontal: AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.md),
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
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                label,
                textAlign: TextAlign.center,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: isSelected
                      ? scheme.onPrimaryContainer
                      : scheme.onSurface,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
