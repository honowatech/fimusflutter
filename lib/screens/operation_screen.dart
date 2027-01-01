import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../models/ussd_operation.dart';
import '../models/ussd_history.dart';
import '../services/ussd_service.dart';
import '../config/platform_capabilities.dart';
import '../providers/ussd_provider.dart';
import '../providers/history_provider.dart';
import '../providers/profile_provider.dart';
import 'package:flutter_native_contact_picker/flutter_native_contact_picker.dart';
import 'package:flutter_native_contact_picker/model/contact.dart';
import 'package:monitrack/l10n/app_localizations.dart';
import 'qr_scanner_screen.dart';
import '../utils/currency_converter.dart';
import '../utils/formatters.dart';
import '../utils/ussd_formatter.dart';
import '../providers/expense_provider.dart';
import '../providers/account_provider.dart';
import '../models/expense.dart';
import '../widgets/app_feedback.dart';
import '../widgets/category_form_field.dart';
import '../providers/auth_provider.dart';
import 'package:uuid/uuid.dart';
import '../widgets/app_icons.dart';
import '../widgets/app_list_row.dart';
import '../widgets/app_pickers.dart';
import '../widgets/amount_text.dart';
import '../utils/app_theme.dart';

class OperationScreen extends StatefulWidget {
  final UssdOperation operation;

  const OperationScreen({super.key, required this.operation});

  @override
  State<OperationScreen> createState() => _OperationScreenState();
}

class _OperationScreenState extends State<OperationScreen> {
  final _formKey = GlobalKey<FormState>();
  final Map<String, String> _fieldValues = {};
  bool _includeFees = false;
  bool _buyForAnother = false;
  bool _saveAsExpense = false;
  String? _selectedCategory;
  String? _selectedAccountId;

  // Contrôleurs pour lecture en temps réel (affichage récapitulatif)
  final Map<String, TextEditingController> _controllers = {};

  bool get _isOrange => widget.operation.provider.toLowerCase().contains('orange');
  bool get _isMTN => widget.operation.provider.toLowerCase().contains('mtn');

  bool get _isCreditPurchase =>
      widget.operation.category.toLowerCase() == 'crédit' ||
      widget.operation.category.toLowerCase() == 'credit' ||
      widget.operation.name.toLowerCase().contains('crédit');

  bool get _isMerchantPayment =>
      widget.operation.name.toLowerCase().contains('marchand') ||
      widget.operation.name.toLowerCase().contains('merchant') ||
      widget.operation.category.toLowerCase().contains('marchand') ||
      widget.operation.category.toLowerCase().contains('merchant');

  bool get _isMoneyTransfer =>
      (widget.operation.category.toLowerCase() == 'transfert' && !widget.operation.name.toLowerCase().contains('marchand')) ||
      widget.operation.name.toLowerCase().contains('transfert');

  bool get _canSaveAsExpense => _isMerchantPayment || _isMoneyTransfer || _isCreditPurchase;

  // Les règles fiscales et tarifaires étant identiques pour tous les
  // émetteurs de monnaie électronique (Orange comme MTN), le calcul est commun.
  bool get _supportsWithdrawalFees => _isMoneyTransfer && (_isOrange || _isMTN);

  // PALETTE VOLONTAIREMENT FIGÉE : ces deux teintes sont les couleurs
  // d'identité des opérateurs (Orange / MTN), elles distinguent l'émetteur et
  // ne doivent pas fusionner avec `warning`. Elles restent suffisamment
  // lumineuses (#F57C00 / #FF8F00) pour rester lisibles sur surface sombre.
  Color get _operatorAccentColor => _isOrange
      ? const Color(0xFFF57C00)
      : (_isMTN
          ? const Color(0xFFFF8F00)
          : Theme.of(context).colorScheme.primary);

  @override
  void initState() {
    super.initState();
    for (final field in widget.operation.requiredFields) {
      _controllers[field] = TextEditingController();
    }
    if (_isCreditPurchase) {
      _controllers['contact'] = TextEditingController();
    }
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  bool _isPhoneField(String field) {
    final lower = field.toLowerCase();
    return lower == 'contact' || 
           lower == 'phone' || 
           lower == 'number' || 
           lower == 'numero' || 
           lower == 'numéro' ||
           lower == 'destinataire' || 
           lower == 'recipient' ||
           lower == 'telephone' || 
           lower == 'msisdn' ||
           lower == 'tel';
  }

  bool _isAmountField(String field) {
    final lower = field.toLowerCase();
    return lower == 'amount' ||
           lower == 'montant' ||
           lower == 'somme' ||
           lower == 'valeur';
  }

  bool _isMerchantCodeField(String field) {
    final lower = field.toLowerCase();
    return lower == 'merchant_code' ||
           lower == 'code_marchand' ||
           lower == 'merchant' ||
           lower == 'marchand' ||
           lower == 'code';
  }

  /// Retourne le libellé lisible d'un champ selon son identifiant.
  String _fieldLabel(String field) {
    final l10n = AppLocalizations.of(context)!;
    final currency = Provider.of<ProfileProvider>(context, listen: false).profile.currency;
    if (_isPhoneField(field)) {
      return l10n.recipientNumber;
    }
    if (_isAmountField(field)) {
      return l10n.amountToTransfer(currency);
    }
    if (_isMerchantCodeField(field)) {
      return l10n.merchantCode;
    }
    return field[0].toUpperCase() + field.substring(1);
  }

  /// Retourne le texte d'aide sous le champ.
  String? _fieldHint(String field) {
    final l10n = AppLocalizations.of(context)!;
    final currency = Provider.of<ProfileProvider>(context, listen: false).profile.currency;
    if (_isPhoneField(field)) {
      return null;
    }
    if (_isAmountField(field)) {
      return _supportsWithdrawalFees ? l10n.limitPerOperation(currency) : null;
    }
    return null;
  }

  // --------------------------------------------------------------------------
  // Calcul des frais de retrait + taxes d'État (TTA 0,2 % + droit fixe 4 FCFA)
  // --------------------------------------------------------------------------

  /// Frais de retrait selon les tranches opérateur.
  double _withdrawalFee(double amount) {
    if (amount <= 3333) {
      // De 0 à 3 333 FCFA : 54 FCFA forfaitaires.
      return 54;
    } else if (amount <= 266666) {
      // De 3 334 à 266 666 FCFA : 1,5 % du montant + 4 FCFA (droit fixe 2025).
      return (amount * 0.015) + 4;
    } else {
      // De 266 667 à 500 000 FCFA : 4 004 FCFA forfaitaires.
      return 4004;
    }
  }

  /// TTA : Taxe sur les Transferts d'Argent — 0,2 % (loi de finances 2022).
  double _tta(double amount) => amount * 0.002;

  /// Total des frais (retrait + TTA).
  double _calculateTransferFees(double amount) => _withdrawalFee(amount) + _tta(amount);

  // --------------------------------------------------------------------------
  // Sélection d'un contact depuis le carnet d'adresses
  // --------------------------------------------------------------------------
  Future<void> _pickContact(TextEditingController controller) async {
    try {
      final FlutterNativeContactPicker picker = FlutterNativeContactPicker();
      final Contact? contact = await picker.selectContact();
      
      // La version 0.0.12 du package utilise Contact et selectContact.
      // On récupère le premier numéro si une liste existe, ou le numéro sélectionné.
      String? number = contact?.selectedPhoneNumber ?? 
                      (contact?.phoneNumbers != null && contact!.phoneNumbers!.isNotEmpty 
                        ? contact.phoneNumbers!.first 
                        : null);

      if (number != null) {
        // Nettoyer le numéro pour ne garder que les chiffres
        String cleanNumber = number.replaceAll(RegExp(r'\D'), '');
        // Si le numéro commence par l'indicatif Cameroun (237) et fait plus de 9 chiffres, on le nettoie pour garder le numéro local à 9 chiffres
        if (cleanNumber.startsWith('237') && cleanNumber.length > 9) {
          cleanNumber = cleanNumber.substring(3);
        }
        controller.text = cleanNumber;
        setState(() {});
      }
    } catch (e) {
      // L'utilisateur a annulé ou une erreur est survenue (ex: permission refusée)
    }
  }

  // --------------------------------------------------------------------------
  // Récupération du montant saisi en temps réel
  // --------------------------------------------------------------------------
  double? get _currentAmount {
    final amountField = widget.operation.requiredFields.firstWhere(
      _isAmountField,
      orElse: () => 'amount',
    );
    final raw = _controllers[amountField]?.text.trim() ?? '';
    return double.tryParse(raw.replaceAll(RegExp(r'\s+'), '').replaceAll(',', '.'));
  }

  // --------------------------------------------------------------------------
  // Exécution de l'opération USSD
  // --------------------------------------------------------------------------

  void _execute() async {
    final ussdProvider = Provider.of<UssdProvider>(context, listen: false);
    final historyProvider = Provider.of<HistoryProvider>(context, listen: false);

    final operator = ussdProvider.getOperatorById(widget.operation.provider);
    final providerName = operator?.name ?? widget.operation.provider;

    if (_formKey.currentState!.validate()) {
      _formKey.currentState!.save();

      String templateToUse = widget.operation.activeTemplate;
      
      if (_isCreditPurchase && _buyForAnother) {
        if (!templateToUse.contains('{contact}') && !templateToUse.contains('{phone}')) {
          if (widget.operation.id == 'orange_credit' || widget.operation.provider.toLowerCase().contains('orange')) {
            if (templateToUse.contains('*2*1*')) {
              templateToUse = templateToUse.replaceAll('*2*1*', '*2*2*{contact}*');
            } else {
              templateToUse = templateToUse.replaceAll('{amount}', '{contact}*{amount}');
            }
          } else if (widget.operation.id == 'mtn_credit' || widget.operation.provider.toLowerCase().contains('mtn')) {
            if (templateToUse.contains('*3*1*1*')) {
              templateToUse = templateToUse.replaceAll('*3*1*1*', '*3*1*2*{contact}*');
            } else if (templateToUse.contains('*3*1*')) {
              templateToUse = templateToUse.replaceAll('*3*1*', '*3*1*2*{contact}*');
            } else {
              templateToUse = templateToUse.replaceAll('{amount}', '{contact}*{amount}');
            }
          } else {
            templateToUse = templateToUse.replaceAll('{amount}', '{contact}*{amount}');
          }
        }
      }

      Map<String, String> processedValues = {};
      _controllers.forEach((key, controller) {
        if (_isAmountField(key)) {
          processedValues[key] = controller.text.replaceAll(RegExp(r'\s+'), '').replaceAll(',', '.');
        } else {
          processedValues[key] = controller.text.trim();
        }
      });

      // Calcul spécial pour les transferts (Orange et MTN) avec frais de retrait
      final amountField = widget.operation.requiredFields.firstWhere(
        _isAmountField,
        orElse: () => '',
      );
      if (_supportsWithdrawalFees && _includeFees && amountField.isNotEmpty) {
        double? baseAmount = double.tryParse(processedValues[amountField] ?? '');
        if (baseAmount != null) {
          double fees = _calculateTransferFees(baseAmount);
          int totalAmount = (baseAmount + fees).round();
          processedValues[amountField] = totalAmount.toString();
        }
      }

      final String builtCode = UssdFormatter.buildFinalCode(templateToUse, processedValues);

      try {
        final execution =
            await UssdService.executeUssd(templateToUse, processedValues);
        if (execution == UssdExecution.copiedForManualDial && mounted) {
          // Web : le code n'a pas été composé, l'utilisateur doit le faire
          // lui-même ; il est déjà dans le presse-papiers.
          showAppToast(
            context,
            AppLocalizations.of(context)!.ussdCopiedForManualDial(builtCode),
            duration: const Duration(seconds: 6),
          );
        }

        // Ajout à l'historique avec le code final réel exécuté
        historyProvider.addHistoryEntry(UssdHistory(
          id: const Uuid().v4(),
          operationName: widget.operation.name,
          providerName: providerName,
          ussdCode: builtCode,
          date: DateTime.now(),
        ));
        
        if (_canSaveAsExpense && _saveAsExpense) {
          final expenseProvider = Provider.of<ExpenseProvider>(context, listen: false);
          final accountProvider = Provider.of<AccountProvider>(context, listen: false);
          
          final authProvider = Provider.of<AuthProvider>(context, listen: false);
          final profileProvider = Provider.of<ProfileProvider>(context, listen: false);
          final currentUserId = authProvider.user?['id']?.toString() ?? authProvider.user?['uuid']?.toString();
          final currentUserName = '${profileProvider.profile.firstName} ${profileProvider.profile.lastName}'.trim();
          
          double? baseAmount = amountField.isNotEmpty
              ? double.tryParse(processedValues[amountField] ?? '')
              : null;
          if (baseAmount != null) {
              double totalAmount = baseAmount;
              if (_supportsWithdrawalFees && _includeFees) {
                  totalAmount += _calculateTransferFees(baseAmount);
              }
              
              String expenseTitle = widget.operation.name;
              final merchantField = widget.operation.requiredFields.firstWhere(
                _isMerchantCodeField,
                orElse: () => '',
              );
              if (_isMerchantPayment && merchantField.isNotEmpty && processedValues[merchantField] != null && processedValues[merchantField]!.isNotEmpty) {
                expenseTitle += ' - ${processedValues[merchantField]}';
              } else if (_isMoneyTransfer || _isCreditPurchase) {
                final phoneVal = processedValues['contact'] ?? processedValues['phone'] ?? processedValues['recipient'];
                if (phoneVal != null && phoneVal.isNotEmpty) {
                  expenseTitle += ' - $phoneVal';
                }
              }
              
              // Écriture de l'opération et imputation au solde (converties)
              // portées par le provider, dans une transaction unique.
              final result = await expenseProvider.addExpenseWithBalance(
                Expense(
                    id: const Uuid().v4(),
                    title: expenseTitle,
                    amount: totalAmount,
                    category: _selectedCategory ?? 'Autre',
                    date: DateTime.now(),
                    type: 'expense',
                    accountId: _selectedAccountId,
                    creatorId: currentUserId,
                    creatorName: currentUserName.isNotEmpty ? currentUserName : null,
                ),
                accountProvider: accountProvider,
              );

              // Le code USSD, lui, est déjà parti : on ne peut plus l'annuler.
              // L'utilisateur doit donc savoir que la dépense n'a pas été
              // enregistrée, sans quoi il croirait sa trésorerie à jour.
              if (!result.isSuccess && mounted) {
                final l10n = AppLocalizations.of(context)!;
                showAppToast(
                  context,
                  result.isRateUnavailable
                      ? l10n.balanceRateUnavailable(
                          result.missingFrom ?? '?', result.missingTo ?? '?')
                      : l10n.operationNotFound,
                  kind: AppToastKind.error,
                );
              }
          }
        }
      } catch (e) {
        if (mounted) {
          showAppToast(context,
                    UssdException.message(AppLocalizations.of(context)!, e));
        }
      }
    }
  }

  // --------------------------------------------------------------------------
  // Construction du récapitulatif des frais (affiché dynamiquement)
  // --------------------------------------------------------------------------

  Widget _buildFeesBreakdown(Color color) {
    final amount = _currentAmount;
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    if (amount == null || amount <= 0) {
      return Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Row(
          children: [
            Icon(AppIcons.info, color: scheme.onSurfaceVariant, size: 18),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                l10n.enterAmountToSeeFees,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      );
    }

    final wFee = _withdrawalFee(amount);
    final tta = _tta(amount);
    final totalFees = wFee + tta;
    final total = amount + totalFees;

    final currency = Provider.of<ProfileProvider>(context, listen: false).profile.currency;
    // Libellé de devise affiché à côté des montants du récapitulatif.
    final currencyLabel = MoneyFormatter.label(null, currency);
    String withdrawalLabel;
    if (amount <= 3333) {
      withdrawalLabel = l10n.feeFlat3333(currency);
    } else if (amount <= 266666) {
      withdrawalLabel = l10n.feePercent266666(currency);
    } else {
      withdrawalLabel = l10n.feeFlatMax(currency);
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(AppIcons.receipt, color: color, size: 18),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  l10n.feesBreakdown,
                  style: theme.textTheme.labelLarge?.copyWith(color: color),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          _feeRow(l10n.amountToSend, amount, currencyLabel),
          const Divider(height: AppSpacing.lg),
          _feeRow(
            l10n.withdrawalFees(withdrawalLabel),
            wFee,
            currencyLabel,
            isSecondary: true,
          ),
          const SizedBox(height: AppSpacing.xs),
          _feeRow(
            l10n.ttaTax,
            tta,
            currencyLabel,
            isSecondary: true,
          ),
          const Divider(height: AppSpacing.lg),
          _feeRow(
            l10n.totalFees,
            totalFees,
            currencyLabel,
            isBold: true,
            color: _operatorAccentColor,
          ),
          const SizedBox(height: AppSpacing.md),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(
              vertical: AppSpacing.md,
              horizontal: AppSpacing.md,
            ),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.amountDebited,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                AmountText(total, currency: currencyLabel),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Ligne du récapitulatif : libellé à gauche, montant aligné à droite.
  ///
  /// Les lignes de détail ([isSecondary]) sont en petit corps ; [color] teinte
  /// le libellé et le montant (couleur de l'opérateur sur le total des frais).
  Widget _feeRow(
    String label,
    double value,
    String currencyLabel, {
    bool isSecondary = false,
    bool isBold = false,
    Color? color,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final labelStyle =
        (isSecondary ? theme.textTheme.bodySmall : theme.textTheme.bodyMedium)
            ?.copyWith(
      fontWeight: isBold ? FontWeight.w600 : null,
      color: color ?? (isSecondary ? scheme.onSurfaceVariant : null),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(child: Text(label, style: labelStyle)),
          const SizedBox(width: AppSpacing.md),
          AmountText(
            value,
            currency: currencyLabel,
            size: isSecondary ? AmountSize.small : AmountSize.regular,
            color: color,
          ),
        ],
      ),
    );
  }

  /// Carte d'option à interrupteur (frais, achat pour un tiers, dépense) :
  /// filet teinté aux couleurs de l'opérateur quand l'option est active.
  Widget _optionCard({
    required IconData icon,
    required String label,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final accent = _operatorAccentColor;
    return Card(
      margin: EdgeInsets.zero,
      color: value ? accent.withValues(alpha: 0.08) : scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: BorderSide(
          color: value ? accent.withValues(alpha: 0.4) : scheme.outlineVariant,
        ),
      ),
      child: SwitchListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        secondary: Icon(
          icon,
          color: value ? accent : scheme.onSurfaceVariant,
        ),
        title: Text(
          label,
          style: theme.textTheme.bodyLarge?.copyWith(
            fontWeight: FontWeight.w500,
            color: value ? accent : null,
          ),
        ),
        value: value,
        activeColor: accent,
        onChanged: onChanged,
      ),
    );
  }

  // --------------------------------------------------------------------------
  // Build
  // --------------------------------------------------------------------------

  /// Devise dans laquelle la dépense associée à l'opération sera enregistrée :
  /// celle du compte imputé s'il en porte une, sinon celle du profil. Même règle
  /// que celle appliquée par `ExpenseProvider` à la création.
  String _entryCurrency(BuildContext context) {
    final profileCurrency =
        Provider.of<ProfileProvider>(context).profile.currency;
    final accountCurrency = Provider.of<AccountProvider>(context)
        .accounts
        .where((a) => a.id == _selectedAccountId)
        .firstOrNull
        ?.currency;
    return CurrencyConverter.resolveForNewOperation(
          accountCurrency: accountCurrency,
          profileCurrency: profileCurrency,
        ) ??
        profileCurrency;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final ussdProvider = Provider.of<UssdProvider>(context);
    final currency = Provider.of<ProfileProvider>(context).profile.currency;
    final operator = ussdProvider.getOperatorById(widget.operation.provider);
    final providerName = operator?.name ?? widget.operation.provider;

    final color = Theme.of(context).colorScheme.primary;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.operation.name),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                // Carte d'information opérateur / template
                Card(
                  margin: EdgeInsets.zero,
                  child: AppListRow(
                    icon: AppIcons.operator,
                    iconColor: _operatorAccentColor,
                    title: l10n.operatorLabel(providerName),
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),

                // Champs de saisie
                ...widget.operation.requiredFields.map((field) {
                  final isAmount = _isAmountField(field);
                  final controller = _controllers[field]!;

                  final inputField = Padding(
                    padding: const EdgeInsets.only(
                      bottom: AppSpacing.lg,
                      top: AppSpacing.xs,
                    ),
                    child: TextFormField(
                      controller: controller,
                      decoration: InputDecoration(
                        labelText: _fieldLabel(field),
                        helperText: _fieldHint(field),
                        prefixIcon: Icon(
                          isAmount ? AppIcons.payments : AppIcons.phone,
                        ),
                        suffixIcon: _isPhoneField(field)
                            ? (PlatformCapabilities.of(context).canPickContact
                                ? IconButton(
                                    tooltip: l10n.pickContactTooltip,
                                    icon: Icon(AppIcons.contactPhone, color: _operatorAccentColor),
                                    onPressed: () => _pickContact(controller),
                                  )
                                : null)
                            : _isMerchantCodeField(field)
                                ? IconButton(
                                    tooltip: l10n.scanMerchantCode,
                                    icon: Icon(AppIcons.qrScan, color: _operatorAccentColor),
                                    onPressed: () async {
                                      final result = await Navigator.push(
                                        context,
                                        MaterialPageRoute(builder: (context) => const QrScannerScreen()),
                                      );
                                      if (result != null && result is String && mounted) {
                                        controller.text = result;
                                        setState(() {});
                                      }
                                    },
                                  )
                                : null,
                        suffixText: isAmount ? currency : null,
                      ),
                      keyboardType: isAmount || _isPhoneField(field) || _isMerchantCodeField(field)
                          ? TextInputType.number
                          : TextInputType.text,
                      inputFormatters: isAmount
                          ? [AmountInputFormatter()]
                          : (_isPhoneField(field) || _isMerchantCodeField(field))
                              ? [FilteringTextInputFormatter.digitsOnly]
                              : null,
                      onChanged: (_) {
                        // Rafraîchit l'affichage du récapitulatif en temps réel
                        if (isAmount && _supportsWithdrawalFees && _includeFees) {
                          setState(() {});
                        }
                      },
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return l10n.fieldRequired;
                        }
                        if (isAmount) {
                          final v = double.tryParse(value.replaceAll(RegExp(r'\s+'), '').replaceAll(',', '.'));
                          if (v == null || v <= 0) {
                            return l10n.pleaseEnterValidAmount;
                          }
                          if (_supportsWithdrawalFees && v > 500000) {
                            return l10n.regulatoryLimitExceeded(Provider.of<ProfileProvider>(context, listen: false).profile.currency);
                          }
                        }
                        return null;
                      },
                      onSaved: (value) {
                        if (value != null) {
                          _fieldValues[field] = value.trim();
                        }
                      },
                    ),
                  );

                  if (isAmount && _supportsWithdrawalFees) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        inputField,
                        _optionCard(
                          icon: AppIcons.calculator,
                          label: l10n.includeWithdrawalFees,
                          value: _includeFees,
                          onChanged: (val) {
                            setState(() {
                              _includeFees = val;
                            });
                          },
                        ),
                        const SizedBox(height: AppSpacing.lg),
                      ],
                    );
                  }

                  if (isAmount && _isCreditPurchase) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        inputField,
                        _optionCard(
                          icon: AppIcons.contact,
                          label: l10n.buyForAnother,
                          value: _buyForAnother,
                          onChanged: (val) {
                            setState(() {
                              _buyForAnother = val;
                            });
                          },
                        ),
                        const SizedBox(height: AppSpacing.md),
                        if (_buyForAnother) ...[
                          TextFormField(
                            controller: _controllers['contact'],
                            decoration: InputDecoration(
                              labelText: l10n.recipientNumber,
                              prefixIcon: const Icon(AppIcons.phone),
                              // Pas de carnet d'adresses sur web : saisie manuelle.
                              suffixIcon: PlatformCapabilities.of(context).canPickContact
                                  ? IconButton(
                                      tooltip: l10n.pickContactTooltip,
                                      icon: Icon(AppIcons.contactPhone, color: _operatorAccentColor),
                                      onPressed: () => _pickContact(_controllers['contact']!),
                                    )
                                  : null,
                            ),
                            keyboardType: TextInputType.number,
                            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                            validator: (value) {
                              if (_buyForAnother && (value == null || value.trim().isEmpty)) {
                                  return l10n.fieldRequired;
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: AppSpacing.lg),
                          ],
                        ],
                      );
                    }

                    return inputField;
                  }).toList(),

                  // Enregistrement comme dépense pour le paiement marchand ou transfert d'argent
                  if (_canSaveAsExpense) ...[
                    _optionCard(
                      icon: AppIcons.receipt,
                      label: l10n.saveAsExpense,
                      value: _saveAsExpense,
                      onChanged: (val) {
                        setState(() {
                          _saveAsExpense = val;
                          if (!val) {
                            _selectedCategory = null;
                            _selectedAccountId = null;
                          }
                        });
                      },
                    ),
                    const SizedBox(height: AppSpacing.md),
                    if (_saveAsExpense) ...[
                      CategoryFormField(
                        categories:
                            Provider.of<ExpenseProvider>(context).expenseCategories,
                        initialValue: _selectedCategory,
                        labelText: l10n.category,
                        validator: (val) => _saveAsExpense &&
                                (val == null || val.trim().isEmpty)
                            ? l10n.pleaseChooseCategory
                            : null,
                        onChanged: (val) => setState(() {
                          _selectedCategory = val;
                        }),
                        onSaved: (val) => _selectedCategory = val,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      // Devise dans laquelle la dépense sera enregistrée :
                      // celle du compte imputé, sinon celle du profil. Sans ce
                      // rappel, un compte en devise étrangère se règle à
                      // l'aveugle.
                      Row(
                        children: [
                          Icon(AppIcons.currencyExchange,
                              size: 16,
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Text(
                              l10n.entryCurrencyHint(_entryCurrency(context)),
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                                  ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                      if (Provider.of<AccountProvider>(context).accounts.isNotEmpty)
                        AppSelectField<String?>(
                          value: (Provider.of<AccountProvider>(context).accounts.any((a) => a.id == _selectedAccountId)) ? _selectedAccountId : null,
                          decoration: InputDecoration(
                            labelText: l10n.linkedAccountOptional,
                            hintText: l10n.noAccount,
                          ),
                          options: [
                            AppSelectOption<String?>(
                              value: null,
                              label: l10n.noAccount,
                            ),
                            ...Provider.of<AccountProvider>(context).accounts.map((acc) => AppSelectOption<String?>(
                              value: acc.id,
                              label: acc.name.isNotEmpty ? acc.name : l10n.untitled,
                              icon: AppIcons.account,
                            )),
                          ],
                          onChanged: (val) {
                            setState(() {
                              _selectedAccountId = val;
                            });
                          },
                        ),
                      const SizedBox(height: AppSpacing.lg),
                    ],
                  ],

                  // Récapitulatif des frais (affiché uniquement si le switch est actif)
                  if (_supportsWithdrawalFees && _includeFees) ...[
                    _buildFeesBreakdown(color),
                    const SizedBox(height: AppSpacing.xl),
                  ],

                  const SizedBox(height: AppSpacing.sm),

                  // Bouton Exécuter (forme et couleurs du thème)
                  ElevatedButton.icon(
                    onPressed: _execute,
                    icon: const Icon(AppIcons.phone),
                    label: Text(l10n.executeOperation),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                ],
              ),
            ),
          ),
        ),
    );
  }
}
