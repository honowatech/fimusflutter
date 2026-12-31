import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/google_sign_in_config.dart';
import '../providers/auth_provider.dart';
import '../providers/profile_provider.dart';
import '../services/auth_service.dart';
import '../widgets/searchable_country_dropdown.dart';
import 'package:monitrack/l10n/app_localizations.dart';
import 'password_reset_screen.dart';
import 'register_screen.dart';
import '../widgets/app_feedback.dart';
import '../widgets/google_web_sign_in_button.dart';
import '../widgets/app_icons.dart';
import '../widgets/section_header.dart';
import '../widgets/skeleton.dart';
import '../utils/app_theme.dart';
import '../widgets/submit_on_enter.dart';

class LoginScreen extends StatefulWidget {
  /// Mode « Ajouter un compte » (multicompte) : ouvert depuis le profil
  /// pendant qu'un compte est déjà connecté. La connexion réussie ajoute
  /// une session et bascule dessus sans déconnecter l'autre compte.
  final bool addAccountMode;

  const LoginScreen({super.key, this.addAccountMode = false});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;
  bool _obscurePassword = true;

  /// Web : `authenticate()` n'existe pas, la connexion Google passe par le
  /// bouton Google Identity Services et aboutit dans ce flux d'événements.
  StreamSubscription<GoogleSignInAuthenticationEvent>? _googleEvents;
  bool _googleWebReady = false;

  @override
  void initState() {
    super.initState();
    if (kIsWeb && GoogleSignInConfig.isAvailable) _initGoogleWeb();
  }

  @override
  void dispose() {
    _googleEvents?.cancel();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _initGoogleWeb() async {
    try {
      // Sur web, `serverClientId` est interdit (assert du plugin) : seul
      // l'identifiant Web compte, et c'est lui que l'API doit accepter.
      await GoogleSignIn.instance.initialize(
        clientId: GoogleSignInConfig.webClientId,
      );
      _googleEvents = GoogleSignIn.instance.authenticationEvents.listen(
        (event) {
          if (event is GoogleSignInAuthenticationEventSignIn) {
            _completeGoogleLogin(event.user);
          }
        },
        onError: (Object error) {
          debugPrint('LoginScreen: événement Google Sign-In en erreur : $error');
          if (!mounted) return;
          showAppToast(
            context,
            AppLocalizations.of(context)!.googleSignInGenericError,
            kind: AppToastKind.error,
          );
        },
      );
      if (mounted) setState(() => _googleWebReady = true);
    } catch (e) {
      debugPrint('LoginScreen: initialisation Google Sign-In web impossible : $e');
    }
  }


  String _sanitizePseudo(String input) {
    const withAccents    = 'àáâãäåèéêëìíîïòóôõöùúûüçñýÿÀÁÂÃÄÅÈÉÊËÌÍÎÏÒÓÔÕÖÙÚÛÜÇÑÝ';
    const withoutAccents = 'aaaaaaeeeeiiiiiooooouuuucnyyAAAAAAEEEEIIIIIOOOOOUUUUCNY';
    String result = input;
    for (int i = 0; i < withAccents.length; i++) {
      result = result.replaceAll(withAccents[i], withoutAccents[i]);
    }
    result = result.toLowerCase().replaceAll(RegExp(r'[^a-z0-9_-]'), '_');
    result = result.replaceAll(RegExp(r'[_]{2,}'), '_').replaceAll(RegExp(r'[-]{2,}'), '-');
    result = result.replaceAll(RegExp(r'^[_|-]+|[_|-]+$'), '');
    if (result.length > 15) {
      result = result.substring(0, 15);
      result = result.replaceAll(RegExp(r'[_|-]+$'), '');
    }
    return result;
  }

  List<String> _generatePseudoSuggestions(String? displayName) {
    if (displayName == null || displayName.trim().isEmpty) return [];

    final List<String> suggestions = [];
    final sanitizedFull = _sanitizePseudo(displayName);

    final parts = displayName
        .trim()
        .split(RegExp(r'\s+'))
        .map((p) => _sanitizePseudo(p))
        .where((p) => p.isNotEmpty)
        .toList();

    if (parts.isNotEmpty) {
      if (sanitizedFull.isNotEmpty && sanitizedFull.length >= 3) {
        suggestions.add(sanitizedFull);
      }
      if (parts.first.length >= 3) {
        suggestions.add(parts.first);
      }
      if (parts.length > 1 && parts.last.length >= 3) {
        suggestions.add(parts.last);
      }
      if (parts.length > 1 && parts.first.isNotEmpty && parts.last.isNotEmpty) {
        final combined = _sanitizePseudo('${parts.first}_${parts.last}');
        if (combined.length >= 3) {
          suggestions.add(combined);
        }
      }
      if (parts.first.isNotEmpty) {
        final withYear = _sanitizePseudo('${parts.first}${DateTime.now().year % 100}');
        if (withYear.length >= 3) {
          suggestions.add(withYear);
        }
      }
    }

    return suggestions
        .where((s) => s.length >= 3 && s.length <= 15)
        .toSet()
        .toList();
  }

  Future<Map<String, dynamic>?> _showGoogleRegistrationBottomSheet(String? defaultName, {String? errorMessage}) async {
    final authService = AuthService();
    List<Map<String, dynamic>> countries = [];
    bool isLoadingCountries = true;
    int? selectedCountryId;
    String selectedType = 'particulier';

    final suggestions = _generatePseudoSuggestions(defaultName);

    String defaultPseudo = '';
    if (defaultName != null && defaultName.trim().isNotEmpty) {
      final sanitized = _sanitizePseudo(defaultName);
      if (sanitized.isNotEmpty) {
        defaultPseudo = sanitized;
      } else {
        defaultPseudo = defaultName.toLowerCase().replaceAll(RegExp(r'\s+'), '_');
      }
    }
    final pseudoController = TextEditingController(text: defaultPseudo);

    try {
      final prefs = await SharedPreferences.getInstance();
      selectedCountryId = prefs.getInt('selected_country_id');
    } catch (_) {}

    return showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      // Fond, arrondi et poignée : ceux du thème (`bottomSheetTheme`).
      showDragHandle: true,
      builder: (BuildContext context) {
        final l10n = AppLocalizations.of(context)!;
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setModalState) {
            if (isLoadingCountries && countries.isEmpty) {
              authService.getCountries().then((list) {
                setModalState(() {
                  countries = List<Map<String, dynamic>>.from(list);
                  isLoadingCountries = false;
                });
              }).catchError((_) {
                setModalState(() {
                  isLoadingCountries = false;
                });
              });
            }

            final theme = Theme.of(context);
            return Padding(
              padding: EdgeInsets.only(
                left: AppSpacing.xl,
                right: AppSpacing.xl,
                bottom: MediaQuery.of(context).viewInsets.bottom +
                    MediaQuery.of(context).padding.bottom +
                    AppSpacing.xl,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      l10n.finalizeRegistration,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleLarge,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      l10n.finalizeRegistrationDesc,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    if (errorMessage != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.lg),
                        child: Text(
                          errorMessage,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.error,
                            fontWeight: FontWeight.w600,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),

                    TextFormField(
                      controller: pseudoController,
                      decoration: InputDecoration(
                        labelText: l10n.username,
                        prefixIcon: const Icon(AppIcons.at),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      l10n.uniqueIdentifierDesc,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    if (suggestions.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        l10n.suggestionsLabel,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.sm,
                        children: suggestions.map((suggestion) {
                          final isSelected = pseudoController.text.trim() == suggestion;
                          return ChoiceChip(
                            label: Text('@$suggestion'),
                            selected: isSelected,
                            onSelected: (selected) {
                              if (selected) {
                                setModalState(() {
                                  pseudoController.text = suggestion;
                                });
                              }
                            },
                            labelStyle: theme.textTheme.labelMedium?.copyWith(
                              color: isSelected
                                  ? theme.colorScheme.onPrimaryContainer
                                  : theme.colorScheme.onSurface,
                            ),
                          );
                        }).toList(),
                      ),
                    ],

                    SectionHeader(l10n.accountType),
                    Row(
                      children: [
                        Expanded(
                          child: _TypeChoice(
                            icon: AppIcons.profileSelected,
                            label: l10n.individualProfile,
                            isSelected: selectedType == 'particulier',
                            onTap: () {
                              setModalState(() => selectedType = 'particulier');
                            },
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: _TypeChoice(
                            icon: AppIcons.business,
                            label: l10n.professionalProfile,
                            isSelected: selectedType == 'professionnel',
                            onTap: () {
                              setModalState(() => selectedType = 'professionnel');
                            },
                          ),
                        ),
                      ],
                    ),

                    SectionHeader(l10n.countryOfResidence),
                    isLoadingCountries
                        // Bloc à la taille du champ pendant le chargement.
                        ? const Skeleton(height: 56, radius: AppRadius.md)
                        : SearchableCountryDropdown<int>(
                            countries: countries,
                            initialValue: selectedCountryId,
                            labelBuilder: (country) => country['name'] as String? ?? '',
                            valueBuilder: (country) => country['id'] as int,
                            hint: l10n.selectCountry,
                            decoration: const InputDecoration(
                              prefixIcon: Icon(AppIcons.flag),
                            ),
                            onChanged: (v) {
                              setModalState(() => selectedCountryId = v);
                            },
                          ),
                    const SizedBox(height: AppSpacing.xl),

                    ElevatedButton(
                      onPressed: selectedCountryId == null
                          ? null
                          : () {
                              final pseudo = pseudoController.text.trim();
                              if (pseudo.isEmpty) {
                                showAppToast(context, l10n.pleaseEnterUsername);
                                return;
                              }
                              if (pseudo.length < 3 || pseudo.length > 15) {
                                showAppToast(context, l10n.pseudoLength);
                                return;
                              }
                              final validPseudoRegex = RegExp(r'^[a-zA-Z0-9_-]+$');
                              if (!validPseudoRegex.hasMatch(pseudo)) {
                                showAppToast(context, l10n.pseudoFormat);
                                return;
                              }
                              Navigator.pop(context, {
                                'type': selectedType,
                                'country_id': selectedCountryId,
                                'pseudo': pseudo,
                              });
                            },
                      child: Text(l10n.confirmAndRegister),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _loginWithGoogle() async {
    setState(() => _isLoading = true);

    final l10n = AppLocalizations.of(context)!;
    final bool isIos = Theme.of(context).platform == TargetPlatform.iOS;
    final googleSignIn = GoogleSignIn.instance;
    try {
      await googleSignIn.initialize(
        clientId: isIos ? GoogleSignInConfig.iosClientId : null,
        serverClientId: GoogleSignInConfig.serverClientId,
      );
    } catch (e) {
      // initialize() est la seule étape hors du try/catch principal : sans
      // cette protection, une exception ici laissait le bouton bloqué en
      // chargement sans aucun message.
      debugPrint('LoginScreen: initialisation Google Sign-In impossible : $e');
      if (mounted) {
        showAppToast(
          context,
          l10n.googleSignInGenericError,
          kind: AppToastKind.error,
        );
        setState(() => _isLoading = false);
      }
      return;
    }

    final GoogleSignInAccount googleUser;
    try {
      final account = await googleSignIn.attemptLightweightAuthentication();
      if (account != null) {
        googleUser = account;
      } else {
        googleUser = await googleSignIn.authenticate();
      }
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        setState(() => _isLoading = false);
        return;
      }

      String errorMessage;
      switch (e.code) {
        case GoogleSignInExceptionCode.interrupted:
          errorMessage = l10n.googleSignInInterrupted;
          break;
        case GoogleSignInExceptionCode.uiUnavailable:
          errorMessage = l10n.googleSignInNoAccount;
          break;
        case GoogleSignInExceptionCode.clientConfigurationError:
          errorMessage = l10n.googleSignInUnavailable;
          break;
        case GoogleSignInExceptionCode.providerConfigurationError:
          errorMessage = l10n.googleSignInUpdatePlayServices;
          break;
        case GoogleSignInExceptionCode.userMismatch:
          errorMessage = l10n.googleSignInAccountChanged;
          break;
        default:
          debugPrint('LoginScreen: GoogleSignInException ${e.code} — ${e.description}');
          errorMessage = l10n.googleSignInGenericError;
      }
      if (mounted) {
        showAppToast(context, errorMessage, kind: AppToastKind.error);
        setState(() => _isLoading = false);
      }
      return;
    } catch (e) {
      debugPrint('LoginScreen: authentification Google impossible : $e');
      if (mounted) {
        showAppToast(
          context,
          l10n.googleSignInGenericError,
          kind: AppToastKind.error,
        );
        setState(() => _isLoading = false);
      }
      return;
    }

    await _completeGoogleLogin(googleUser);
  }

  /// Suite commune à toutes les plateformes une fois un compte Google obtenu
  /// (bouton natif sur mobile, événement du SDK sur web) : jeton ID, appel de
  /// l'API, complément d'inscription si le compte est nouveau.
  Future<void> _completeGoogleLogin(GoogleSignInAccount googleUser) async {
    if (!mounted) return;
    final l10n = AppLocalizations.of(context)!;
    final googleSignIn = GoogleSignIn.instance;
    setState(() => _isLoading = true);

    try {
      final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
      final String? idToken = googleAuth.idToken;

      if (idToken == null) {
        throw Exception("Impossible d'obtenir le jeton ID Google.");
      }

      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final profileProvider = Provider.of<ProfileProvider>(context, listen: false);

      if (googleUser.photoUrl != null) {
        profileProvider.updateProfile(profileProvider.profile.copyWith(photoUrl: googleUser.photoUrl));
      }

      try {
        await authProvider.loginWithGoogle(
          context,
          idToken: idToken,
          name: googleUser.displayName,
        );
        if (mounted) {
          Navigator.popUntil(context, (route) => route.isFirst);
        }
      } on GoogleAuthNeedsRegistrationException catch (_) {
        if (mounted) {
          String? currentPseudo = googleUser.displayName;
          String? errorMessage;
          
          while (true) {
            final extraInfo = await _showGoogleRegistrationBottomSheet(currentPseudo, errorMessage: errorMessage);
            if (extraInfo == null) {
              setState(() => _isLoading = false);
              return;
            }
            
            setState(() => _isLoading = true);
            String currentIdToken = idToken;
            
            try {
              await authProvider.loginWithGoogle(
                context,
                idToken: currentIdToken,
                name: googleUser.displayName,
                type: extraInfo['type'] as String,
                countryId: extraInfo['country_id'] as int,
                pseudo: extraInfo['pseudo'] as String,
              );
              if (mounted) {
                Navigator.popUntil(context, (route) => route.isFirst);
                return;
              }
            } on PseudoTakenException catch (e) {
               currentPseudo = extraInfo['pseudo'] as String;
               errorMessage = e.message;
               setState(() => _isLoading = false);
               continue;
            } on InvalidGoogleTokenException catch (_) {
               // Sur web, pas de ré-authentification silencieuse possible
               // (`authenticate()` n'existe pas) : erreur générique, et
               // l'utilisateur recliquera sur le bouton Google.
               if (!googleSignIn.supportsAuthenticate()) rethrow;
               try {
                 final newGoogleUser = await googleSignIn.attemptLightweightAuthentication() ?? await googleSignIn.authenticate();
                 final newAuth = await newGoogleUser.authentication;
                 if (newAuth.idToken != null) {
                   currentIdToken = newAuth.idToken!;
                   await authProvider.loginWithGoogle(
                     context,
                     idToken: currentIdToken,
                     name: newGoogleUser.displayName,
                     type: extraInfo['type'] as String,
                     countryId: extraInfo['country_id'] as int,
                     pseudo: extraInfo['pseudo'] as String,
                   );
                    if (mounted) {
                      Navigator.popUntil(context, (route) => route.isFirst);
                      return;
                    }
                 }
               } catch (e) {
                 rethrow;
               }
            }
          }
        }
      }
    } catch (e) {
      // Détail technique gardé dans les logs, message générique à l'écran.
      debugPrint('LoginScreen._loginWithGoogle a échoué : $e');
      if (mounted) {
        showAppToast(
          context,
          l10n.googleSignInGenericError,
          kind: AppToastKind.error,
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _login() async {
    final l10n = AppLocalizations.of(context)!;
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    if (email.isEmpty || password.isEmpty) {
      showAppToast(context, l10n.pleaseFillAllFields);
      return;
    }

    setState(() => _isLoading = true);
    
    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      await authProvider.login(context, email, password);
      if (mounted) {
        Navigator.popUntil(context, (route) => route.isFirst);
      }
    } on DeviceAccountLimitException catch (e) {
      if (mounted) {
        showAppToast(
          context,
          e.message.isNotEmpty
              ? e.message
              : l10n.deviceAccountLimit(e.max),
          kind: AppToastKind.warning,
          duration: const Duration(seconds: 4),
        );
      }
    } catch (e) {
      if (mounted) {
        showAppToast(context, e.toString(), kind: AppToastKind.error);
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  /// Ouvre le parcours de réinitialisation par code (sprint 7).
  ///
  /// L'ancienne boîte de dialogue appelait `POST /api/forgot-password` et
  /// annonçait « un nouveau mot de passe vous a été envoyé » : depuis que le
  /// serveur envoie un **code** au lieu d'un mot de passe, ce message était
  /// faux et l'utilisateur n'avait aucun écran pour saisir le code. Le lien
  /// mène donc maintenant à [PasswordResetScreen], qui porte les trois étapes.
  Future<void> _openPasswordReset() async {
    final l10n = AppLocalizations.of(context)!;
    final done = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => PasswordResetScreen(
          initialEmail: _emailController.text.trim(),
        ),
      ),
    );
    if (!mounted || done != true) return;
    // Le serveur a révoqué toutes les sessions : on le dit ici, une fois
    // l'écran de connexion revenu, plutôt que dans un écran qui se ferme.
    showAppToast(
      context,
      l10n.passwordResetSuccess,
      kind: AppToastKind.success,
      duration: const Duration(seconds: 6),
    );
  }

  // Entrée dans un champ valide le formulaire, comme son bouton principal.
  @override
  Widget build(BuildContext context) => SubmitOnEnter(
        onSubmit: _isLoading ? null : _login,
        child: _buildForm(context),
      );

  Widget _buildForm(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;
    
    return Scaffold(
      // Gabarit des écrans d'entrée : fond de page neutre du thème et contenu
      // centré, limité à `_maxContentWidth` (utile sur le web).
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _maxContentWidth),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.addAccountMode) ...[
                    Align(
                      alignment: Alignment.centerLeft,
                      child: IconButton(
                        tooltip: l10n.back,
                        icon: const Icon(AppIcons.back),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                  Image.asset(
                    'assets/images/logo.png',
                    height: 96,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text(
                    widget.addAccountMode
                        ? l10n.addAccountSubtitle
                        : l10n.loginSubtitle,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xxl),
                  TextField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: InputDecoration(
                      labelText: l10n.emailOrUsername,
                      prefixIcon: Icon(AppIcons.profile),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  TextField(
                    controller: _passwordController,
                    obscureText: _obscurePassword,
                    decoration: InputDecoration(
                      labelText: l10n.password,
                      prefixIcon: const Icon(AppIcons.lock),
                      suffixIcon: IconButton(
                        tooltip: _obscurePassword ? l10n.showPassword : l10n.hidePassword,
                        icon: Icon(
                          _obscurePassword ? AppIcons.hidden : AppIcons.visible,
                        ),
                        onPressed: () {
                          setState(() => _obscurePassword = !_obscurePassword);
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: _isLoading ? null : _openPasswordReset,
                      child: Text(l10n.forgotPassword),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  ElevatedButton(
                    onPressed: _isLoading ? null : _login,
                    child: _isLoading
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            // Bouton désactivé pendant l'envoi : la roue garde
                            // la couleur du thème, lisible sur son fond.
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(l10n.loginAction),
                  ),
                  // Connexion Google : bouton natif sur mobile ; sur web,
                  // bouton Google Identity Services, et seulement si un
                  // identifiant client Web a été fourni au build (sinon la
                  // section entière disparaît, séparateur compris).
                  if (GoogleSignInConfig.isAvailable) ...[
                    const SizedBox(height: AppSpacing.xl),
                    Row(
                      children: [
                        const Expanded(child: Divider()),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.lg,
                          ),
                          child: Text(
                            l10n.orSeparator,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                        const Expanded(child: Divider()),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    if (kIsWeb)
                      // Le bouton GIS n'apparaît qu'une fois le SDK
                      // initialisé ; pendant le chargement, la place est
                      // réservée pour éviter un saut de mise en page.
                      _googleWebReady
                          ? GoogleWebSignInButton(
                              locale: Localizations.localeOf(context).languageCode,
                            )
                          : const SizedBox(height: 44)
                    else
                      OutlinedButton.icon(
                        onPressed: _isLoading ? null : _loginWithGoogle,
                        icon: Image.asset('assets/images/google_logo.png', height: 20, width: 20),
                        label: Text(l10n.continueWithGoogle),
                      ),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                  TextButton(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const RegisterScreen()),
                      );
                    },
                    child: Text.rich(
                      TextSpan(
                        text: l10n.noAccountQuestion,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        children: [
                          TextSpan(
                            text: l10n.registerNow,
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
    );
  }
}

/// Largeur maximale du contenu des écrans d'entrée (bienvenue, connexion,
/// inscription…) : au-delà, la colonne reste centrée.
const double _maxContentWidth = 440;

/// Carte de choix du type de compte (feuille d'inscription Google) : filet
/// d'accent et fond `primaryContainer` quand elle est sélectionnée.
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
            // Non sélectionné : aucun fond (transparent volontaire, le filet
            // suffit).
            color: isSelected ? scheme.primaryContainer : Colors.transparent,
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
