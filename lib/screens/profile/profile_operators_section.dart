import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:monitrack/l10n/app_localizations.dart';
import '../../providers/ussd_provider.dart';
import '../../utils/app_theme.dart';
import '../../widgets/app_list_row.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/settings_section_card.dart';
import '../add_operator_screen.dart';
import '../../widgets/app_icons.dart';

/// Carte « Mes opérateurs » de l'onglet « Mon compte ».
///
/// [UssdProvider] modifie sa liste d'opérateurs en place : on garde donc un
/// [Consumer] (et non un `context.select` sur la liste) pour ne pas rater de
/// notification, mais il est désormais localisé à cette carte.
class ProfileOperatorsSection extends StatelessWidget {
  const ProfileOperatorsSection({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Consumer<UssdProvider>(
      builder: (context, ussdProvider, _) {
        final operators = ussdProvider.operators;

        return SettingsSectionCard(
          title: l10n.myOperators,
          action: TextButton.icon(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const AddOperatorScreen(),
                ),
              );
            },
            // Même gabarit compact que l'action texte de `SectionHeader`.
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 32),
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            icon: const Icon(AppIcons.add, size: 18),
            label: Text(l10n.add),
          ),
          children: operators.isEmpty
              ? [
                  EmptyState(
                    icon: AppIcons.sim,
                    title: l10n.noOperatorAvailable,
                    compact: true,
                  ),
                ]
              : operators
                    .map(
                      (op) => Column(
                        children: [
                          AppListRow(
                            icon: AppIcons.operator,
                            title: op.name,
                            subtitle:
                                op.userPhoneNumber ?? l10n.noNumberDefined,
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      AddOperatorScreen(operator: op),
                                ),
                              );
                            },
                          ),
                          if (op != operators.last)
                            const Divider(height: 1),
                        ],
                      ),
                    )
                    .toList(),
        );
      },
    );
  }
}
