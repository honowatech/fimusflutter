import 'package:flutter/material.dart';
import 'package:monitrack/l10n/app_localizations.dart';
import 'package:provider/provider.dart';

import '../models/account.dart';
import '../providers/account_provider.dart';
import '../providers/contact_provider.dart';
import '../utils/app_theme.dart';
import 'add_contact_bottom_sheet.dart';
import 'app_feedback.dart';
import 'app_icons.dart';
import 'app_list_row.dart';
import 'empty_state.dart';
import 'section_header.dart';
import 'skeleton.dart';

/// Dialogue de partage d'un compte (propriétaire) / de consultation de ses
/// membres (invité).
///
/// Source unique : ce dialogue existait auparavant en double, dans
/// `lib/screens/expense/share_account_dialog.dart` et dans
/// `AccountDetailScreen._showShareAccountDialog`. Les deux copies ont été
/// supprimées au profit de ce fichier.
void showShareAccountDialog(BuildContext context, Account account, bool isOwner) {
  final l10n = AppLocalizations.of(context)!;
  final contactProvider = Provider.of<ContactProvider>(context, listen: false);

  showDialog(
    context: context,
    builder: (ctx) {
      final List<int> selectedContactIdsToInvite = [];

      return StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          final theme = Theme.of(dialogContext);
          final scheme = theme.colorScheme;
          final textTheme = theme.textTheme;

          return AlertDialog(
            title: Text(isOwner ? l10n.shareAccount(account.name) : l10n.accountMembers(account.name)),
            content: SizedBox(
              width: double.maxFinite,
              child: FutureBuilder<List<Map<String, dynamic>>>(
                future: Provider.of<AccountProvider>(dialogContext, listen: false).getAccountMembers(account.id),
                builder: (futureContext, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    // Liste des membres en cours de chargement.
                    return const SkeletonList(
                      count: 3,
                      padding: EdgeInsets.zero,
                    );
                  }
                  final members = snapshot.data ?? [];
                  final contacts = contactProvider.contacts;
                  final uninvitedContacts = contacts.where((c) => !members.any((m) => m['id'] == c.id)).toList();

                  return SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (members.isNotEmpty) ...[
                          SectionHeader(
                            l10n.currentMembers,
                            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                          ),
                          ...members.map((member) {
                            final isCreator = member['role'] == 'owner' || (account.ownerId != null && member['id'] == account.ownerId);
                            final email = '${member['email'] ?? ''}';
                            return AppListRow(
                              // Ligne posée dans le dialogue, qui a déjà ses
                              // marges horizontales.
                              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                              icon: isCreator ? AppIcons.star : AppIcons.profileSelected,
                              iconColor: isCreator ? scheme.warning : scheme.primary,
                              title: '${member['name'] ?? l10n.unknown}',
                              subtitle: email.isEmpty ? null : email,
                              trailing: isCreator
                                  ? Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: AppSpacing.sm,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: scheme.warningContainer,
                                        borderRadius: BorderRadius.circular(AppRadius.sm),
                                      ),
                                      child: Text(
                                        'Admin',
                                        style: textTheme.labelSmall?.copyWith(
                                          fontWeight: FontWeight.w600,
                                          color: scheme.onWarningContainer,
                                        ),
                                      ),
                                    )
                                  : null,
                            );
                          }),
                          const Divider(height: AppSpacing.xl),
                        ],

                        if (isOwner) ...[
                          SectionHeader(
                            l10n.shareWithContact,
                            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                            trailing: TextButton.icon(
                              onPressed: () async {
                                final result = await AddContactBottomSheet.show(context, allowLabel: false);
                                if (result != null) {
                                  await contactProvider.fetchContacts();
                                  setDialogState(() {});
                                }
                              },
                              icon: const Icon(AppIcons.contact, size: 16),
                              label: Text(l10n.add),
                              style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                            ),
                          ),
                          if (uninvitedContacts.isEmpty)
                            EmptyState(
                              compact: true,
                              icon: AppIcons.people,
                              title: contacts.isEmpty ? l10n.noContactToShare : 'Tous vos contacts sont déjà membres de ce compte.',
                            )
                          else ...[
                            ListView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: uninvitedContacts.length,
                              itemBuilder: (contactListContext, index) {
                                final contact = uninvitedContacts[index];
                                final isChecked = selectedContactIdsToInvite.contains(contact.id);

                                // Case à cocher conservée telle quelle (même
                                // comportement) ; styles de texte du thème.
                                return CheckboxListTile(
                                  dense: true,
                                  contentPadding: EdgeInsets.zero,
                                  value: isChecked,
                                  secondary: CircleAvatar(
                                    radius: 16,
                                    backgroundColor: scheme.primary.withValues(alpha: 0.12),
                                    child: Text(
                                      contact.displayName.isNotEmpty ? contact.displayName[0].toUpperCase() : '?',
                                      style: textTheme.labelMedium?.copyWith(
                                        color: scheme.primary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  title: Text(
                                    contact.displayName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.w500,
                                      color: scheme.onSurface,
                                    ),
                                  ),
                                  subtitle: Text(
                                    contact.email.isNotEmpty ? contact.email : contact.userCode,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.bodySmall?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                  onChanged: (val) {
                                    setDialogState(() {
                                      if (val == true) {
                                        selectedContactIdsToInvite.add(contact.id);
                                      } else {
                                        selectedContactIdsToInvite.remove(contact.id);
                                      }
                                    });
                                  },
                                );
                              },
                            ),
                            if (selectedContactIdsToInvite.isNotEmpty) ...[
                              const SizedBox(height: AppSpacing.md),
                              ElevatedButton.icon(
                                onPressed: () async {
                                  // Show loader
                                  showDialog(
                                    context: dialogContext,
                                    barrierDismissible: false,
                                    // Envoi en cours : la roue reste (ce n'est
                                    // pas un chargement de liste).
                                    builder: (loaderCtx) => Dialog(
                                      child: Padding(
                                        padding: const EdgeInsets.all(AppSpacing.xl),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const CircularProgressIndicator(),
                                            const SizedBox(width: AppSpacing.lg),
                                            Expanded(
                                              child: Text(
                                                l10n.sharingInProgress,
                                                style: textTheme.bodyLarge?.copyWith(
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  );

                                  try {
                                    await Provider.of<AccountProvider>(dialogContext, listen: false)
                                        .shareAccountWithMultiple(account.id, selectedContactIdsToInvite);
                                    if (dialogContext.mounted) {
                                      Navigator.pop(dialogContext); // Hide loader
                                      showAppToast(
                                        dialogContext,
                                        l10n.accountSharedSuccessMultiple,
                                        kind: AppToastKind.success,
                                      );
                                      selectedContactIdsToInvite.clear();
                                      setDialogState(() {}); // Refresh members list
                                    }
                                  } catch (e) {
                                    if (dialogContext.mounted) {
                                      Navigator.pop(dialogContext); // Hide loader
                                      showAppToast(
                                        dialogContext,
                                        e.toString().replaceAll('Exception: ', ''),
                                        kind: AppToastKind.warning,
                                      );
                                    }
                                  }
                                },
                                icon: const Icon(AppIcons.share, size: 16),
                                label: Text('Inviter les contacts sélectionnés (${selectedContactIdsToInvite.length})'),
                              ),
                            ],
                          ],
                        ],
                      ],
                    ),
                  );
                },
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(l10n.close),
              ),
            ],
          );
        },
      );
    },
  );
}
