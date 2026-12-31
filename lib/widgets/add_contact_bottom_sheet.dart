import 'package:flutter/material.dart';
import 'package:monitrack/l10n/app_localizations.dart';
import 'package:provider/provider.dart';
import '../providers/contact_provider.dart';
import '../utils/app_theme.dart';
import 'app_feedback.dart';
import 'app_icons.dart';
import 'submit_on_enter.dart';

class AddContactBottomSheet extends StatefulWidget {
  const AddContactBottomSheet({super.key, this.allowLabel = true});

  /// Propose aussi le mode « simple libellé ». À désactiver là où seul un vrai
  /// contact a un sens (liste des contacts, partage d'un compte).
  final bool allowLabel;

  /// Displays the bottom sheet and returns the created Contact or a Map/String depending on mode.
  static Future<dynamic> show(BuildContext context, {bool allowLabel = true}) {
    return showModalBottomSheet<dynamic>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(ctx).viewInsets.bottom +
              MediaQuery.of(ctx).padding.bottom,
        ),
        child: AddContactBottomSheet(allowLabel: allowLabel),
      ),
    );
  }

  @override
  State<AddContactBottomSheet> createState() => _AddContactBottomSheetState();
}

class _AddContactBottomSheetState extends State<AddContactBottomSheet> {
  final _formKey = GlobalKey<FormState>();
  final _pseudoController = TextEditingController();
  final _aliasController = TextEditingController();
  final _labelNameController = TextEditingController();
  
  String _selectedMode = 'fimus'; // 'fimus' or 'label'
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void dispose() {
    _pseudoController.dispose();
    _aliasController.dispose();
    _labelNameController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final l10n = AppLocalizations.of(context)!;

    if (_selectedMode == 'label') {
      // Un libellé est purement local : le serveur exige un code et refusait
      // chaque appel en 422.
      Navigator.pop(context,
          {'mode': 'label', 'value': _labelNameController.text.trim()});
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final messenger = ScaffoldMessenger.of(context);
    try {
      final alias = _aliasController.text.trim();
      final newContact = await context.read<ContactProvider>().addContact(
            _pseudoController.text.trim(),
            alias: alias.isNotEmpty ? alias : null,
          );
      if (!mounted) return;
      Navigator.pop(context, {'mode': 'fimus', 'contact': newContact});
      messenger.showAppToast(l10n.contactAdded);
    } catch (e) {
      // Affichée dans la feuille : une SnackBar passerait derrière elle.
      if (mounted) {
        setState(() =>
            _errorMessage = e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // Entrée dans un champ valide le formulaire, comme son bouton principal.
  @override
  Widget build(BuildContext context) => SubmitOnEnter(
        onSubmit: _isLoading ? null : _submit,
        child: _buildForm(context),
      );

  Widget _buildForm(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.addContactTitle,
              style: theme.textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.xl),
            if (widget.allowLabel) ...[
              SegmentedButton<String>(
                segments: [
                  ButtonSegment(
                    value: 'fimus',
                    icon: const Icon(AppIcons.profileSelected),
                    label: Text(l10n.contactModeUser(l10n.appTitle)),
                  ),
                  ButtonSegment(
                    value: 'label',
                    icon: const Icon(AppIcons.label),
                    label: Text(l10n.contactModeLabel),
                  ),
                ],
                selected: {_selectedMode},
                onSelectionChanged: _isLoading
                    ? null
                    : (Set<String> newSelection) {
                        setState(() {
                          _selectedMode = newSelection.first;
                          _errorMessage = null;
                        });
                      },
              ),
              const SizedBox(height: AppSpacing.lg),
            ],
            if (_selectedMode == 'fimus') ...[
              Text(
                l10n.addContactsExplanation,
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: scheme.onSurfaceVariant),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.lg),
              TextFormField(
                controller: _pseudoController,
                decoration: InputDecoration(
                  labelText: l10n.username,
                  hintText: 'Ex: jean_dupont',
                  prefixIcon: const Icon(AppIcons.at),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return l10n.pleaseEnterUsername;
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.lg),
              TextFormField(
                controller: _aliasController,
                decoration: InputDecoration(
                  labelText: '${l10n.title} / Alias (${l10n.optionalLabel})',
                  hintText: 'Surnom',
                  prefixIcon: const Icon(AppIcons.badge),
                ),
              ),
            ] else ...[
              Text(
                l10n.contactLabelExplanation,
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: scheme.onSurfaceVariant),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.lg),
              TextFormField(
                controller: _labelNameController,
                decoration: InputDecoration(
                  labelText: l10n.contactLabelName,
                  hintText: l10n.contactLabelHint,
                  prefixIcon: const Icon(AppIcons.label),
                ),
                textCapitalization: TextCapitalization.words,
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return l10n.fieldRequired;
                  }
                  return null;
                },
              ),
            ],
            if (_errorMessage != null) ...[
              const SizedBox(height: AppSpacing.lg),
              Semantics(
                liveRegion: true,
                child: Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: scheme.errorContainer,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: Row(
                    children: [
                      Icon(AppIcons.error,
                          size: 20, color: scheme.onErrorContainer),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          _errorMessage!,
                          style: theme.textTheme.bodyMedium
                              ?.copyWith(color: scheme.onErrorContainer),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.xl),
            // Forme et couleurs : celles du bouton principal du thème.
            ElevatedButton(
              onPressed: _isLoading ? null : _submit,
              child: _isLoading
                  ? SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor:
                            AlwaysStoppedAnimation<Color>(scheme.onPrimary),
                      ),
                    )
                  : Text(l10n.add),
            ),
          ],
        ),
      ),
    );
  }
}
