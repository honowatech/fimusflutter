import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import 'package:monitrack/l10n/app_localizations.dart';

import '../models/account.dart';
import '../models/contact.dart';
import '../providers/account_provider.dart';
import '../providers/auth_provider.dart';
import '../providers/contact_provider.dart';
import '../providers/profile_provider.dart';
import '../utils/app_theme.dart';
import '../utils/formatters.dart';
import 'app_feedback.dart';
import 'empty_state.dart';
import 'add_contact_bottom_sheet.dart';
import 'app_icons.dart';
import 'submit_on_enter.dart';

class AddAccountBottomSheet extends StatefulWidget {
  final VoidCallback? onSuccess;
  final Account? existingAccount;

  const AddAccountBottomSheet({super.key, this.onSuccess, this.existingAccount});

  static Future<void> show(BuildContext context, {VoidCallback? onSuccess, Account? existingAccount}) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(ctx).viewInsets.bottom +
              MediaQuery.of(ctx).padding.bottom,
        ),
        child: AddAccountBottomSheet(onSuccess: onSuccess, existingAccount: existingAccount),
      ),
    );
  }

  @override
  State<AddAccountBottomSheet> createState() => _AddAccountBottomSheetState();
}

class _AddAccountBottomSheetState extends State<AddAccountBottomSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _balanceController = TextEditingController();

  /// Solde tel qu'affiché à l'ouverture : tant que le texte n'a pas bougé, le
  /// solde n'a pas été corrigé, même si l'affichage l'a arrondi.
  String _initialBalanceText = '';
  
  bool _isLoading = false;
  final List<Contact> _selectedContacts = [];

  @override
  void initState() {
    super.initState();
    if (widget.existingAccount != null) {
      _nameController.text = widget.existingAccount!.name;
      _balanceController.text = widget.existingAccount!.balance == 0.0 ? '' : widget.existingAccount!.balance.formatAmount();
      _initialBalanceText = _balanceController.text;
    }
    
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<ContactProvider>().fetchContacts();
      }
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _balanceController.dispose();
    super.dispose();
  }

  void _openMultiContactSelector() {
    final l10n = AppLocalizations.of(context)!;
    final contactProvider = Provider.of<ContactProvider>(context, listen: false);
    final allContacts = contactProvider.contacts;
    
    final tempSelected = List<Contact>.from(_selectedContacts);
    String searchQuery = '';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (dialogCtx, setSheetState) {
            final filteredContacts = allContacts.where((c) {
              if (searchQuery.isEmpty) return true;
              final q = searchQuery.toLowerCase();
              return c.displayName.toLowerCase().contains(q) ||
                     c.userCode.toLowerCase().contains(q) ||
                     c.email.toLowerCase().contains(q);
            }).toList();

            final sheetTheme = Theme.of(dialogCtx);
            final scheme = sheetTheme.colorScheme;

            return Container(
              padding: EdgeInsets.only(
                left: AppSpacing.lg,
                right: AppSpacing.lg,
                top: AppSpacing.lg,
                bottom: AppSpacing.lg + MediaQuery.of(dialogCtx).padding.bottom,
              ),
              height: MediaQuery.of(context).size.height * 0.7,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          l10n.selectContacts,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: sheetTheme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: l10n.close,
                        icon: const Icon(AppIcons.close),
                        onPressed: () => Navigator.pop(sheetContext),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  // Champ de recherche : fond et contour du thème.
                  TextField(
                    decoration: InputDecoration(
                      hintText: l10n.search,
                      prefixIcon: const Icon(AppIcons.search, size: 20),
                      isDense: true,
                    ),
                    onChanged: (val) {
                      setSheetState(() {
                        searchQuery = val;
                      });
                    },
                  ),
                  const SizedBox(height: AppSpacing.md),
                  // Button add new contact
                  OutlinedButton.icon(
                    onPressed: () async {
                      final result = await AddContactBottomSheet.show(context, allowLabel: false);
                      if (result != null && result['contact'] != null && result['contact'] is Contact) {
                        final Contact newC = result['contact'];
                        await contactProvider.fetchContacts();
                        setSheetState(() {
                          if (!tempSelected.any((c) => c.id == newC.id)) {
                            tempSelected.add(newC);
                          }
                        });
                      }
                    },
                    icon: const Icon(AppIcons.contact, size: 18),
                    label: Text(l10n.addContactTitle),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  const Divider(height: 1),
                  // Contacts list
                  Expanded(
                    child: filteredContacts.isEmpty
                        ? EmptyState(
                            compact: true,
                            icon: AppIcons.people,
                            title: allContacts.isEmpty
                                ? l10n.noContactToShare
                                : l10n.noContactFound,
                          )
                        : ListView.builder(
                            itemCount: filteredContacts.length,
                            itemBuilder: (ctx, index) {
                              final contact = filteredContacts[index];
                              final isSelected = tempSelected.any((c) => c.id == contact.id);

                              // Case à cocher conservée telle quelle (même
                              // comportement) ; styles de texte du thème.
                              return CheckboxListTile(
                                value: isSelected,
                                contentPadding: EdgeInsets.zero,
                                secondary: CircleAvatar(
                                  backgroundColor: scheme.primary.withValues(alpha: 0.12),
                                  child: Text(
                                    contact.displayName.isNotEmpty
                                        ? contact.displayName[0].toUpperCase()
                                        : '?',
                                    style: sheetTheme.textTheme.titleSmall?.copyWith(
                                      color: scheme.primary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                title: Text(
                                  contact.displayName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: sheetTheme.textTheme.bodyLarge?.copyWith(
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                subtitle: Text(
                                  contact.email.isNotEmpty ? contact.email : contact.userCode,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: sheetTheme.textTheme.bodySmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                                onChanged: (checked) {
                                  setSheetState(() {
                                    if (checked == true) {
                                      if (!tempSelected.any((c) => c.id == contact.id)) {
                                        tempSelected.add(contact);
                                      }
                                    } else {
                                      tempSelected.removeWhere((c) => c.id == contact.id);
                                    }
                                  });
                                },
                              );
                            },
                          ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  // Validation button
                  ElevatedButton(
                    onPressed: () {
                      setState(() {
                        _selectedContacts.clear();
                        _selectedContacts.addAll(tempSelected);
                      });
                      Navigator.pop(sheetContext);
                    },
                    child: Text('${l10n.validate} (${tempSelected.length})'),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
    });
    bool isSuccessLocally = false;

    try {
      final newAccountName = _nameController.text.trim();
      final balanceText = _balanceController.text.replaceAll(RegExp(r'\s+'), '').replaceAll(',', '.');
      final initialBalance = double.tryParse(balanceText) ?? 0.0;

      final accountProvider = Provider.of<AccountProvider>(context, listen: false);
      final selectedContactIds = _selectedContacts.map((c) => c.id).toList();

      if (widget.existingAccount == null) {
        // Le créateur est le propriétaire ; les contacts choisis ne sont que
        // des membres, ajoutés par le partage plus bas.
        final owner = context.read<ProfileProvider>().profile;
        final ownerName = '${owner.firstName} ${owner.lastName}'.trim();
        final ownerId = int.tryParse(
            '${context.read<AuthProvider>().user?['id'] ?? ''}');
        final newAccount = Account(
          id: const Uuid().v4(),
          name: newAccountName,
          balance: initialBalance,
          ownerId: ownerId,
          ownerName: ownerName.isNotEmpty ? ownerName : null,
          isShared: _selectedContacts.isNotEmpty,
        );
        
        // `AccountProvider.addAccount` pousse déjà la création au serveur :
        // le `SyncService().push()` qui suivait ici doublait l'envoi.
        await accountProvider.addAccount(newAccount);
        isSuccessLocally = true;

        if (selectedContactIds.isNotEmpty) {
          await accountProvider.shareAccountWithMultiple(newAccount.id, selectedContactIds);
        }
      } else {
        final balanceCorrected = _balanceController.text != _initialBalanceText;
        await accountProvider.updateAccount(
          widget.existingAccount!.copyWith(
            name: newAccountName,
            balance: balanceCorrected ? initialBalance : null,
            isShared: _selectedContacts.isNotEmpty ? true : widget.existingAccount!.isShared,
          ),
          balanceCorrected: balanceCorrected,
        );
        isSuccessLocally = true;

        if (selectedContactIds.isNotEmpty) {
          await accountProvider.shareAccountWithMultiple(widget.existingAccount!.id, selectedContactIds);
        }
      }

      if (mounted) {
        Navigator.pop(context); // Close bottom sheet
        WidgetsBinding.instance.addPostFrameCallback((_) {
          widget.onSuccess?.call();
        });
      }
    } catch (e) {
      if (mounted) {
        String errorMessage = "Une erreur s'est produite. Veuillez réessayer.";
        String errorString = e.toString().toLowerCase();
        bool isNetworkOrSyncError = errorString.contains('dioexception') || 
                                    errorString.contains('socketexception') || 
                                    errorString.contains('network') || 
                                    errorString.contains('connexion') ||
                                    errorString.contains('404');
        
        if (isSuccessLocally && isNetworkOrSyncError) {
           errorMessage = "Le compte a été enregistré sur votre téléphone. Il sera partagé dès le retour de la connexion internet.";
        } else {
           errorMessage = e.toString().replaceAll('Exception: ', '').replaceAll('Erreur : ', '');
        }

        // Bandeau commun : neutre pour un souci de réseau (le compte est
        // enregistré localement), avertissement sinon.
        showAppToast(
          context,
          errorMessage,
          kind: isNetworkOrSyncError
              ? AppToastKind.neutral
              : AppToastKind.warning,
          icon: isNetworkOrSyncError ? AppIcons.offline : null,
          duration: const Duration(seconds: 5),
        );

        if (isSuccessLocally) {
          Navigator.pop(context); // Close bottom sheet if already saved locally
          WidgetsBinding.instance.addPostFrameCallback((_) {
            widget.onSuccess?.call();
          });
        }
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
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
    final profileCurrency = Provider.of<ProfileProvider>(context, listen: false).profile.currency;
    // Un compte existant garde sa devise, quelle que soit celle d'affichage.
    final currency = widget.existingAccount?.currency ?? profileCurrency;

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.existingAccount == null ? l10n.addAccount : l10n.editAccount,
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: AppSpacing.xl),
            TextFormField(
              controller: _nameController,
              autofocus: true,
              decoration: InputDecoration(
                labelText: l10n.accountName,
                prefixIcon: const Icon(AppIcons.expenses),
              ),
              validator: (val) {
                if (val == null || val.trim().isEmpty) {
                  return l10n.pleaseEnterName;
                }
                return null;
              },
            ),
            const SizedBox(height: AppSpacing.lg),
            TextFormField(
              controller: _balanceController,
              decoration: InputDecoration(
                labelText: widget.existingAccount == null
                    ? l10n.initialBalance
                    : l10n.currentBalance,
                prefixIcon: const Icon(AppIcons.money),
                suffixText: MoneyFormatter.display(currency),
              ),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [AmountInputFormatter()],
            ),
            const SizedBox(height: AppSpacing.lg),
            
            // Section Partage Multi-Contacts
            Container(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.xs,
                AppSpacing.xs,
                AppSpacing.md,
              ),
              decoration: BoxDecoration(
                border: Border.all(color: scheme.outlineVariant),
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      // Section partage : suit la couleur de marque (teal par
                      // defaut) au lieu d'un teal fige.
                      Icon(AppIcons.people, size: 20, color: scheme.primary),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          l10n.shareWithContacts,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: _openMultiContactSelector,
                        icon: const Icon(AppIcons.add, size: 18),
                        label: Text(
                          _selectedContacts.isEmpty ? l10n.addContactsToShare : 'Modifier (${_selectedContacts.length})',
                        ),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                            vertical: AppSpacing.xs,
                          ),
                          visualDensity: VisualDensity.compact,
                        ),
                      ),
                    ],
                  ),
                  if (_selectedContacts.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(right: AppSpacing.sm),
                      child: Text(
                        // Un compte déjà partagé n'est pas « personnel » : ses
                        // membres se gèrent depuis le bouton de partage.
                        widget.existingAccount?.isShared == true
                            ? l10n.sharedAccountBadge
                            : 'Aucun contact sélectionné (Compte personnel)',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    )
                  else
                    Padding(
                      padding: const EdgeInsets.only(
                        top: AppSpacing.xs,
                        right: AppSpacing.sm,
                      ),
                      child: Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.xs,
                        children: _selectedContacts.map((contact) {
                          return Chip(
                            avatar: CircleAvatar(
                              backgroundColor: scheme.primary,
                              child: Text(
                                contact.displayName.isNotEmpty
                                    ? contact.displayName[0].toUpperCase()
                                    : '?',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: scheme.onPrimary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            // Fond, filet et texte de la puce : ceux du thème.
                            label: Text(contact.displayName),
                            deleteIcon: const Icon(AppIcons.cancel, size: 16),
                            onDeleted: () {
                              setState(() {
                                _selectedContacts.removeWhere((c) => c.id == contact.id);
                              });
                            },
                          );
                        }).toList(),
                      ),
                    ),
                ],
              ),
            ),
            
            const SizedBox(height: AppSpacing.xl),
            // Bouton principal : forme, hauteur et couleurs du thème.
            ElevatedButton(
              onPressed: _isLoading ? null : _submit,
              child: _isLoading
                  ? SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        // Le bouton est désactivé pendant l'envoi : la roue
                        // suit la couleur de son contenu désactivé.
                        valueColor: AlwaysStoppedAnimation<Color>(
                          scheme.onSurfaceVariant,
                        ),
                      ),
                    )
                  : Text(l10n.save),
            ),
          ],
        ),
      ),
    );
  }
}
