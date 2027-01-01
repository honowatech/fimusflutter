import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:monitrack/l10n/app_localizations.dart';
import '../providers/ussd_provider.dart';
import '../providers/profile_provider.dart';
import '../models/ussd_operation.dart';
import '../utils/ussd_formatter.dart';
import '../utils/app_theme.dart';
import '../widgets/app_icons.dart';
import '../widgets/app_list_row.dart';
import '../widgets/submit_on_enter.dart';

class AddOperationScreen extends StatefulWidget {
  final String operatorId;
  const AddOperationScreen({super.key, required this.operatorId});

  @override
  State<AddOperationScreen> createState() => _AddOperationScreenState();
}

class _AddOperationScreenState extends State<AddOperationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _templateController = TextEditingController();
  
  String _name = '';
  List<String> _detectedFields = [];

  @override
  void initState() {
    super.initState();
    _templateController.addListener(_onTemplateChanged);
  }

  @override
  void dispose() {
    _templateController.removeListener(_onTemplateChanged);
    _templateController.dispose();
    super.dispose();
  }

  void _onTemplateChanged() {
    final text = _templateController.text;
    final regex = RegExp(r'\{(\w+)\}');
    final matches = regex.allMatches(text).map((m) => m.group(1)!).toSet().toList();
    
    setState(() {
      _detectedFields = matches;
    });
  }

  void _insertVariable(String varName) {
    final text = _templateController.text;
    final selection = _templateController.selection;
    final variableText = '{$varName}';
    
    int start = selection.start;
    int end = selection.end;
    
    // Si aucune sélection ou curseur non positionné, insérer à la fin
    if (start < 0 || end < 0) {
      start = text.length;
      end = text.length;
    }
    
    final newText = text.replaceRange(start, end, variableText);
    _templateController.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(
        offset: start + variableText.length,
      ),
    );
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

  void _save() {
    if (_formKey.currentState!.validate()) {
      _formKey.currentState!.save();
      final id = 'op_${DateTime.now().millisecondsSinceEpoch}';

      final provider = Provider.of<UssdProvider>(context, listen: false);

      final requiredFields = List<String>.from(_detectedFields);

      provider.addOperation(
        UssdOperation(
          id: id,
          name: _name,
          provider: widget.operatorId,
          defaultTemplate: _templateController.text.trim(),
          requiredFields: requiredFields,
        ),
      );

      Navigator.pop(context);
    }
  }

  // Entrée dans un champ valide le formulaire, comme son bouton principal.
  @override
  Widget build(BuildContext context) => SubmitOnEnter(
        onSubmit: _save,
        child: _buildForm(context),
      );

  Widget _buildForm(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final ussdProvider = Provider.of<UssdProvider>(context);
    final profileProvider = Provider.of<ProfileProvider>(context);
    final currency = profileProvider.profile.currency;
    
    final operator = ussdProvider.getOperatorById(widget.operatorId);
    final operatorName = operator?.name ?? widget.operatorId;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final color = colorScheme.primary;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.newOperation)),
      // Bouton principal collé en bas, remonté au-dessus du clavier.
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.lg + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: ElevatedButton.icon(
            onPressed: _save,
            icon: const Icon(AppIcons.save),
            label: Text(l10n.save),
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Info Opérateur
                Card(
                  margin: const EdgeInsets.only(bottom: AppSpacing.xl),
                  child: AppListRow(
                    icon: AppIcons.sim,
                    title: l10n.operatorLabel(operatorName),
                  ),
                ),

                TextFormField(
                  decoration: InputDecoration(
                    labelText: l10n.operationName,
                    prefixIcon: const Icon(AppIcons.label),
                  ),
                  validator: (val) =>
                      val == null || val.isEmpty ? l10n.required : null,
                  onSaved: (val) => _name = val!.trim(),
                ),
                const SizedBox(height: AppSpacing.lg),

                TextFormField(
                  controller: _templateController,
                  decoration: InputDecoration(
                    labelText: l10n.ussdCodeExample,
                    prefixIcon: const Icon(AppIcons.ussd),
                    helperText: '${l10n.exampleLabel} *150*1*1*{amount}*{phone}#',
                  ),
                  validator: (val) {
                    if (val == null || val.trim().isEmpty) return l10n.required;
                    return UssdFormatter.isDialable(val)
                        ? null
                        : l10n.ussdCodeInvalid;
                  },
                ),
                const SizedBox(height: AppSpacing.sm),

                // Puces de suggestion rapide (Chips)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.ussdQuickInsertChips,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.xs,
                        children: [
                          ActionChip(
                            avatar: Icon(
                              AppIcons.payments,
                              size: 16,
                              color: _chipGreen(colorScheme),
                            ),
                            label: Text(l10n.variableAmount),
                            onPressed: () => _insertVariable('amount'),
                            backgroundColor:
                                _chipGreen(colorScheme).withValues(alpha: 0.08),
                            side: BorderSide(
                              color:
                                  _chipGreen(colorScheme).withValues(alpha: 0.3),
                            ),
                            visualDensity: VisualDensity.compact,
                            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          ActionChip(
                            avatar: Icon(
                              AppIcons.contactPhone,
                              size: 16,
                              color: _chipBlue(colorScheme),
                            ),
                            label: Text(l10n.variableNumber),
                            onPressed: () => _insertVariable('phone'),
                            backgroundColor:
                                _chipBlue(colorScheme).withValues(alpha: 0.08),
                            side: BorderSide(
                              color:
                                  _chipBlue(colorScheme).withValues(alpha: 0.3),
                            ),
                            visualDensity: VisualDensity.compact,
                            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          ActionChip(
                            avatar: Icon(
                              AppIcons.qrScan,
                              size: 16,
                              color: _chipOrange(colorScheme),
                            ),
                            label: Text(l10n.variableMerchantCode),
                            onPressed: () => _insertVariable('merchant_code'),
                            backgroundColor:
                                _chipOrange(colorScheme).withValues(alpha: 0.08),
                            side: BorderSide(
                              color: _chipOrange(colorScheme)
                                  .withValues(alpha: 0.3),
                            ),
                            visualDensity: VisualDensity.compact,
                            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),

                // Aperçu en temps réel (Live Preview)
                _buildLivePreview(color, currency, l10n),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Teintes des puces d'insertion : jetons sémantiques du thème, lisibles en
  /// clair comme en sombre.
  Color _chipGreen(ColorScheme cs) => cs.success;

  Color _chipBlue(ColorScheme cs) => cs.info;

  Color _chipOrange(ColorScheme cs) => cs.warning;

  Widget _buildLivePreview(Color color, String currency, AppLocalizations l10n) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    // Carte du thème : filet `outlineVariant`, coins rognés, sans ombre.
    return Card(
      margin: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // En-tête de l'aperçu
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.md,
            ),
            color: colorScheme.surfaceContainerLow,
            child: Row(
              children: [
                Icon(
                  AppIcons.visible,
                  size: 18,
                  color: colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    l10n.ussdPreviewTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
          
          // Corps de l'aperçu
          Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: _detectedFields.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
                    child: Text(
                      l10n.ussdPreviewEmptyHint('{amount}', '{phone}'),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ..._detectedFields.map((field) {
                        final isAmount = _isAmountField(field);
                        final isPhone = _isPhoneField(field);
                        final isMerchant = _isMerchantCodeField(field);

                        String label = field[0].toUpperCase() + field.substring(1);
                        IconData icon = AppIcons.edit;
                        Widget? suffix;

                        if (isAmount) {
                          label = l10n.ussdAmountToTransferLabel;
                          icon = AppIcons.payments;
                          suffix = Text(
                            currency,
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          );
                        } else if (isPhone) {
                          label = l10n.recipientNumber;
                          icon = AppIcons.phone;
                          suffix = Icon(AppIcons.contactPhone, color: color);
                        } else if (isMerchant) {
                          label = l10n.merchantCode;
                          icon = AppIcons.qrScan;
                          suffix = Icon(AppIcons.qrScan, color: color);
                        }

                        return Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.md),
                          child: InputDecorator(
                            decoration: InputDecoration(
                              labelText: label,
                              prefixIcon: Icon(icon, size: 20),
                              suffixIcon: suffix != null 
                                  ? Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        mainAxisAlignment: MainAxisAlignment.end,
                                        children: [suffix],
                                      ),
                                    )
                                  : null,
                              contentPadding: const EdgeInsets.symmetric(
                                vertical: AppSpacing.sm,
                                horizontal: AppSpacing.md,
                              ),
                            ),
                            child: Text(
                              isAmount ? "10 000" : (isPhone ? "677123456" : "12345"),
                              style: (isAmount
                                      ? theme.textTheme.amount
                                      : theme.textTheme.bodyMedium)
                                  ?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        );
                      }).toList(),

                      // Ajout d'options de frais simulés si montant présent
                      if (_detectedFields.any(_isAmountField)) ...[
                        const SizedBox(height: AppSpacing.sm),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                            vertical: AppSpacing.xs,
                          ),
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.06),
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            border: Border.all(
                              color: color.withValues(alpha: 0.25),
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(AppIcons.calculator, color: color, size: 20),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: Text(
                                  l10n.includeWithdrawalFees,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                              Switch(
                                value: true,
                                onChanged: (_) {},
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
