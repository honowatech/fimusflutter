import 'package:flutter/material.dart';
import 'package:monitrack/l10n/app_localizations.dart';
import 'package:provider/provider.dart';
import '../models/staff_member.dart';
import '../providers/staff_provider.dart';
import '../providers/profile_provider.dart';
import '../utils/app_theme.dart';
import '../widgets/app_feedback.dart';
import '../widgets/app_icons.dart';
import '../utils/formatters.dart';
import '../widgets/submit_on_enter.dart';

class AddStaffScreen extends StatefulWidget {
  final StaffMember? memberToEdit;

  const AddStaffScreen({super.key, this.memberToEdit});

  @override
  State<AddStaffScreen> createState() => _AddStaffScreenState();
}

class _AddStaffScreenState extends State<AddStaffScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  late TextEditingController _roleController;
  late TextEditingController _phoneController;
  late TextEditingController _emailController;
  late TextEditingController _salaryController;
  bool _isLoading = false;

  bool get isEditing => widget.memberToEdit != null;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.memberToEdit?.name ?? '');
    _roleController = TextEditingController(text: widget.memberToEdit?.role ?? '');
    _phoneController = TextEditingController(text: widget.memberToEdit?.phoneNumber ?? '');
    _emailController = TextEditingController(text: widget.memberToEdit?.email ?? '');
    _salaryController = TextEditingController(
      text: widget.memberToEdit?.salary != null
          ? (widget.memberToEdit!.salary! % 1 == 0
              ? widget.memberToEdit!.salary!.toInt().toString()
              : widget.memberToEdit!.salary!.toString())
          : '',
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _roleController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _salaryController.dispose();
    super.dispose();
  }

  Future<void> _saveStaffMember() async {
    if (!_formKey.currentState!.validate()) return;
    final l10n = AppLocalizations.of(context)!;

    final salaryText = _salaryController.text.trim();
    final salary = salaryText.isNotEmpty
        ? double.tryParse(salaryText.replaceAll(',', '.'))
        : null;

    setState(() => _isLoading = true);

    try {
      final provider = Provider.of<StaffProvider>(context, listen: false);
      if (isEditing) {
        final updated = widget.memberToEdit!.copyWith(
          name: _nameController.text.trim(),
          role: _roleController.text.trim().isNotEmpty ? _roleController.text.trim() : null,
          phoneNumber: _phoneController.text.trim().isNotEmpty ? _phoneController.text.trim() : null,
          email: _emailController.text.trim().isNotEmpty ? _emailController.text.trim() : null,
          salary: salary,
        );
        await provider.updateStaffMember(updated);
      } else {
        await provider.addStaffMember(
          name: _nameController.text.trim(),
          role: _roleController.text.trim().isNotEmpty ? _roleController.text.trim() : null,
          phoneNumber: _phoneController.text.trim().isNotEmpty ? _phoneController.text.trim() : null,
          email: _emailController.text.trim().isNotEmpty ? _emailController.text.trim() : null,
          salary: salary,
        );
      }

      if (mounted) {
        showAppToast(
          context,
          isEditing ? l10n.staffUpdated : l10n.staffAdded,
          kind: AppToastKind.success,
        );
        Navigator.pop(context);
      }
    } catch (e) {
      // Détail technique gardé dans les logs, message générique à l'écran.
      debugPrint('AddStaffScreen._saveStaffMember a échoué : $e');
      if (mounted) {
        showAppToast(context, l10n.genericErrorRetry, kind: AppToastKind.error);
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // Entrée dans un champ valide le formulaire, comme son bouton principal.
  @override
  Widget build(BuildContext context) => SubmitOnEnter(
        onSubmit: _isLoading ? null : _saveStaffMember,
        child: _buildForm(context),
      );

  Widget _buildForm(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final currency = context.watch<ProfileProvider>().profile.currency;

    final labelStyle =
        theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600);

    return Scaffold(
      appBar: AppBar(
        title: Text(isEditing ? l10n.editStaffTitle : l10n.newStaffTitle),
      ),
      // Bouton principal collé en bas, remonté au-dessus du clavier.
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg).copyWith(
            bottom: AppSpacing.lg + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: ElevatedButton(
            onPressed: _isLoading ? null : _saveStaffMember,
            child: _isLoading
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(isEditing ? l10n.updateAction : l10n.addStaffAction),
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Nom Complet
              Text(l10n.staffNameLabel, style: labelStyle),
              const SizedBox(height: AppSpacing.sm),
              TextFormField(
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  hintText: l10n.staffNameHint,
                  prefixIcon: const Icon(AppIcons.profile),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return l10n.staffNameRequired;
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.lg),

              // Poste / Rôle
              Text(l10n.staffRoleLabel, style: labelStyle),
              const SizedBox(height: AppSpacing.sm),
              TextFormField(
                controller: _roleController,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  hintText: l10n.staffRoleHint,
                  prefixIcon: const Icon(AppIcons.badge),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),

              // Téléphone
              Text(l10n.phoneNumberLabel, style: labelStyle),
              const SizedBox(height: AppSpacing.sm),
              TextFormField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  hintText: l10n.staffPhoneHint,
                  prefixIcon: const Icon(AppIcons.phone),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),

              // Email
              Text(l10n.emailAddressLabel, style: labelStyle),
              const SizedBox(height: AppSpacing.sm),
              TextFormField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(
                  hintText: l10n.staffEmailHint,
                  prefixIcon: const Icon(AppIcons.email),
                ),
                validator: (value) {
                  final email = value?.trim() ?? '';
                  return email.isEmpty ||
                          RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)
                      ? null
                      : l10n.pleaseEnterValidEmail;
                },
              ),
              const SizedBox(height: AppSpacing.lg),

              // Rémunération / Salaire optionnel
              Text(l10n.staffSalaryLabel(MoneyFormatter.display(currency)), style: labelStyle),
              const SizedBox(height: AppSpacing.sm),
              TextFormField(
                controller: _salaryController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  hintText: l10n.optionalLabel,
                  suffixText: MoneyFormatter.display(currency),
                  prefixIcon: const Icon(AppIcons.payments),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
