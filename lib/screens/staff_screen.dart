import 'package:flutter/material.dart';
import 'package:monitrack/l10n/app_localizations.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/staff_member.dart';
import '../providers/staff_provider.dart';
import '../utils/app_theme.dart';
import '../widgets/app_feedback.dart';
import '../widgets/app_list_row.dart';
import '../widgets/empty_state.dart';
import '../widgets/skeleton.dart';
import 'add_staff_screen.dart';
import '../widgets/app_icons.dart';

class StaffScreen extends StatefulWidget {
  static final GlobalKey<StaffScreenState> globalKey =
      GlobalKey<StaffScreenState>();

  const StaffScreen({super.key});

  @override
  State<StaffScreen> createState() => StaffScreenState();
}

class StaffScreenState extends State<StaffScreen> {
  final TextEditingController _searchController = TextEditingController();

  void handleFabPress() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const AddStaffScreen()),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _callPhone(String phone) async {
    final cleanPhone = phone.replaceAll(RegExp(r'\s+'), '');
    final uri = Uri.parse('tel:$cleanPhone');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  Future<void> _sendSms(String phone) async {
    final cleanPhone = phone.replaceAll(RegExp(r'\s+'), '');
    final uri = Uri.parse('sms:$cleanPhone');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  Future<void> _confirmDeleteStaff(StaffMember member) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showAppConfirm(
      context,
      title: l10n.deleteStaffTitle,
      message: l10n.deleteStaffConfirm(member.name),
      confirmLabel: l10n.delete,
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    await context.read<StaffProvider>().deleteStaffMember(member.id);
    if (mounted) {
      showAppToast(
        context,
        l10n.staffDeleted(member.name),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final staffProvider = context.watch<StaffProvider>();
    final staffList = staffProvider.staffMembers;

    final scheme = theme.colorScheme;
    final searching = _searchController.text.isNotEmpty;

    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Barre de recherche : champ du thème, sans habillage local.
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.sm,
            ),
            child: TextField(
              controller: _searchController,
              onChanged: (val) => staffProvider.setSearchQuery(val),
              decoration: InputDecoration(
                hintText: l10n.searchStaffHint,
                prefixIcon: const Icon(AppIcons.search),
                suffixIcon: searching
                    ? IconButton(
                        tooltip: l10n.clearSearch,
                        icon: const Icon(AppIcons.close),
                        onPressed: () {
                          _searchController.clear();
                          staffProvider.setSearchQuery('');
                        },
                      )
                    : null,
              ),
            ),
          ),

          // Compteur
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.xs,
            ),
            child: Text(
              l10n.staffCount(staffList.length),
              style: theme.textTheme.labelMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),

          // Liste ou état vide
          Expanded(
            child: staffProvider.isLoading
                ? const SingleChildScrollView(
                    physics: NeverScrollableScrollPhysics(),
                    child: SkeletonList(),
                  )
                : staffList.isEmpty
                    ? Center(
                        child: SingleChildScrollView(
                          child: EmptyState(
                            icon: AppIcons.badge,
                            title: searching
                                ? l10n.noStaffFound
                                : l10n.noStaffRecorded,
                            message: searching
                                ? l10n.trySearchAgain
                                : l10n.emptyStaffHint,
                            actionLabel: searching ? null : l10n.addStaffMember,
                            actionIcon: AppIcons.add,
                            onAction: searching ? null : handleFabPress,
                          ),
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: () => staffProvider.loadStaffMembers(),
                        child: ListView.separated(
                          // Marge basse : la liste ne passe pas sous le bouton
                          // flottant de l'écran principal.
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.lg,
                            AppSpacing.sm,
                            AppSpacing.lg,
                            80,
                          ),
                          itemCount: staffList.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: AppSpacing.sm),
                          itemBuilder: (context, index) {
                            final member = staffList[index];
                            final initial = member.name.isNotEmpty
                                ? member.name.substring(0, 1).toUpperCase()
                                : 'S';
                            final role = member.role;
                            final phone = member.phoneNumber;
                            final hasPhone = phone != null && phone.isNotEmpty;

                            return Card(
                              margin: EdgeInsets.zero,
                              child: AppListRow(
                                padding: const EdgeInsets.fromLTRB(
                                  AppSpacing.md,
                                  AppSpacing.md,
                                  AppSpacing.xs,
                                  AppSpacing.md,
                                ),
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          AddStaffScreen(memberToEdit: member),
                                    ),
                                  );
                                },
                                // Avatar à l'initiale
                                leading: CircleAvatar(
                                  radius: 22,
                                  backgroundColor: scheme.primaryContainer,
                                  foregroundColor: scheme.onPrimaryContainer,
                                  child: Text(
                                    initial,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                title: member.name,
                                subtitle: role != null && role.isNotEmpty
                                    ? role
                                    : null,
                                footer: hasPhone
                                    ? Row(
                                        children: [
                                          Icon(
                                            AppIcons.phone,
                                            size: 14,
                                            color: scheme.onSurfaceVariant,
                                          ),
                                          const SizedBox(width: AppSpacing.xs),
                                          Flexible(
                                            child: Text(
                                              phone,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: theme.textTheme.bodySmall
                                                  ?.copyWith(
                                                color: scheme.onSurfaceVariant,
                                              ),
                                            ),
                                          ),
                                        ],
                                      )
                                    : null,
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    // Appel direct
                                    if (hasPhone)
                                      IconButton(
                                        tooltip: l10n.callAction,
                                        icon: Icon(
                                          AppIcons.phone,
                                          color: scheme.primary,
                                          size: 20,
                                        ),
                                        onPressed: () => _callPhone(phone),
                                      ),

                                    // Menu d'options
                                    PopupMenuButton<String>(
                                      icon: const Icon(AppIcons.more),
                                      onSelected: (action) {
                                        if (action == 'edit') {
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (_) => AddStaffScreen(
                                                memberToEdit: member,
                                              ),
                                            ),
                                          );
                                        } else if (action == 'delete') {
                                          _confirmDeleteStaff(member);
                                        }
                                      },
                                      itemBuilder: (ctx) => [
                                        PopupMenuItem(
                                          value: 'edit',
                                          child: Row(
                                            children: [
                                              const Icon(
                                                AppIcons.edit,
                                                size: 20,
                                              ),
                                              const SizedBox(
                                                width: AppSpacing.md,
                                              ),
                                              Text(l10n.modify),
                                            ],
                                          ),
                                        ),
                                        PopupMenuItem(
                                          value: 'delete',
                                          child: Row(
                                            children: [
                                              Icon(
                                                AppIcons.delete,
                                                color: scheme.error,
                                                size: 20,
                                              ),
                                              const SizedBox(
                                                width: AppSpacing.md,
                                              ),
                                              Text(
                                                l10n.delete,
                                                style: TextStyle(
                                                  color: scheme.error,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}
