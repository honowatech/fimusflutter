import 'package:flutter/material.dart';
import 'package:monitrack/l10n/app_localizations.dart';
import 'package:provider/provider.dart';
import '../providers/contact_provider.dart';
import '../providers/expense_provider.dart';
import '../widgets/add_contact_bottom_sheet.dart';
import '../widgets/app_feedback.dart';
import '../widgets/app_icons.dart';
import '../utils/app_theme.dart';
import '../widgets/app_list_row.dart';
import '../widgets/empty_state.dart';
import '../widgets/skeleton.dart';

class ContactsScreen extends StatefulWidget {
  const ContactsScreen({super.key});

  @override
  State<ContactsScreen> createState() => _ContactsScreenState();
}

class _ContactsScreenState extends State<ContactsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ContactProvider>().fetchContacts();
    });
  }

  void _showAddContactBottomSheet() {
    AddContactBottomSheet.show(context, allowLabel: false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final contactProvider = Provider.of<ContactProvider>(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.myContacts),
      ),
      body: contactProvider.isLoading && contactProvider.contacts.isEmpty
          ? const SingleChildScrollView(
              physics: NeverScrollableScrollPhysics(),
              padding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
              child: SkeletonList(),
            )
          : contactProvider.contacts.isEmpty
              ? EmptyState(
                  icon: AppIcons.people,
                  title: l10n.noContactSaved,
                  message: l10n.addContactsExplanation,
                )
              : ListView.builder(
                  // Marge basse : la dernière ligne reste lisible sous le
                  // bouton flottant.
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.sm,
                    AppSpacing.lg,
                    AppSpacing.xxl * 3,
                  ),
                  itemCount: contactProvider.contacts.length,
                  itemBuilder: (context, index) {
                    final contact = contactProvider.contacts[index];
                    final pseudo = contact.pseudo.isNotEmpty ? contact.pseudo : contact.userCode;
                    final subtitleParts = [
                      if (contact.email.isNotEmpty) contact.email,
                      if (pseudo.isNotEmpty) l10n.pseudoTag(pseudo),
                    ];
                    return Card(
                      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: AppListRow(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.lg,
                          AppSpacing.sm,
                          AppSpacing.xs,
                          AppSpacing.sm,
                        ),
                        leading: Container(
                          width: 40,
                          height: 40,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primaryContainer,
                            shape: BoxShape.circle,
                          ),
                          child: Text(
                            contact.displayName.substring(0, 1).toUpperCase(),
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: theme.colorScheme.onPrimaryContainer,
                            ),
                          ),
                        ),
                        title: contact.displayName,
                        subtitle: subtitleParts.isEmpty
                            ? null
                            : subtitleParts.join(' • '),
                        trailing: IconButton(
                          tooltip: l10n.delete,
                          icon: Icon(
                            AppIcons.delete,
                            color: theme.colorScheme.error,
                          ),
                          onPressed: () async {
                            final expenseProvider = context.read<ExpenseProvider>();
                            final contactExpenses = expenseProvider.expenses.where((e) =>
                                e.debtorUserId == contact.id.toString() || e.debtTag == contact.name);
                            final balance = contactExpenses.where((e) => !e.isPlanned)
                                .fold(0.0, (sum, e) => sum + (e.type == 'income' ? e.amount : -e.amount));
                            final hasPlannedDebts = contactExpenses.any((e) => e.isPlanned);
                            
                            final hasActiveDebts = balance != 0 || hasPlannedDebts;

                            if (hasActiveDebts) {
                              showAppToast(
                                context,
                                l10n.contactHasActiveDebts(contact.displayName),
                                kind: AppToastKind.error,
                              );
                              return;
                            }

                            final confirm = await showAppConfirm(
                              context,
                              title: l10n.deleteContact,
                              message: l10n.deleteContactConfirm(contact.displayName),
                              confirmLabel: l10n.delete,
                              cancelLabel: l10n.cancel,
                              destructive: true,
                            );

                            if (confirm && mounted) {
                              try {
                                await context.read<ContactProvider>().deleteContact(contact.id);
                                if (mounted) {
                                  showAppToast(context, l10n.contactDeleted);
                                }
                              } catch (e) {
                                // Détail technique gardé dans les logs,
                                // message générique à l'écran.
                                debugPrint(
                                    'ContactsScreen: suppression du contact impossible : $e');
                                if (mounted) {
                                  showAppToast(
                                    context,
                                    l10n.genericErrorRetry,
                                    kind: AppToastKind.error,
                                  );
                                }
                              }
                            }
                          },
                        ),
                      ),
                    );
                  },
                ),
      floatingActionButton: FloatingActionButton(
        onPressed: _showAddContactBottomSheet,
        tooltip: l10n.addContactTitle,
        child: const Icon(AppIcons.contact),
      ),
    );
  }
}



