import 'package:flutter/material.dart';
import 'package:monitrack/l10n/app_localizations.dart';
import '../screens/add_expense_screen.dart';
import '../screens/add_scheduled_expense_screen.dart';
import '../screens/expense_screen.dart';
import '../screens/main_screen.dart';
import '../utils/app_theme.dart';
import 'add_account_bottom_sheet.dart';
import 'app_icons.dart';
import 'app_list_row.dart';

/// Menu FAB de l'onglet Dépenses (dépense, entrée, compte, programmée).
class AddTransactionSheet {
  static void show(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    showModalBottomSheet(
      context: context,
      // Hauteur libre et contenu défilant : la feuille n'est plus plafonnée
      // aux 9/16 de l'écran, trop justes pour quatre lignes sur petit écran.
      isScrollControlled: true,
      showDragHandle: true,
      builder: (dialogContext) {
        // Pastilles d'identité des quatre actions : teintes sémantiques du
        // thème, lisibles en clair comme en sombre.
        final theme = Theme.of(dialogContext);
        final scheme = theme.colorScheme;

        return SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    0,
                    AppSpacing.lg,
                    AppSpacing.sm,
                  ),
                  child: Text(
                    l10n.newOperation,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                AppListRow(
                  icon: AppIcons.arrowUp,
                  iconColor: scheme.expense,
                  title: l10n.expense,
                  onTap: () {
                    Navigator.pop(dialogContext);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const AddExpenseScreen(isIncome: false),
                      ),
                    );
                  },
                ),
                AppListRow(
                  icon: AppIcons.arrowDown,
                  iconColor: scheme.income,
                  title: l10n.income,
                  onTap: () {
                    Navigator.pop(dialogContext);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const AddExpenseScreen(isIncome: true),
                      ),
                    );
                  },
                ),
                AppListRow(
                  icon: AppIcons.account,
                  iconColor: scheme.info,
                  title: l10n.accountSingular,
                  onTap: () {
                    Navigator.pop(dialogContext);
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      AddAccountBottomSheet.show(context, onSuccess: () {
                        MainScreen.of(context)?.setSelectedIndex(1);
                        ExpenseScreen.navigateToTab(2);
                      });
                    });
                  },
                ),
                AppListRow(
                  icon: AppIcons.schedule,
                  iconColor: scheme.warning,
                  title: l10n.scheduledExpense,
                  onTap: () {
                    Navigator.pop(dialogContext);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const AddScheduledExpenseScreen(),
                      ),
                    );
                  },
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
            ),
          ),
        );
      },
    );
  }
}
