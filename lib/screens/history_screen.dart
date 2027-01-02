import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:monitrack/l10n/app_localizations.dart';
import '../models/ussd_history.dart';
import '../providers/history_provider.dart';
import '../services/ussd_service.dart';
import '../widgets/app_feedback.dart';
import 'package:uuid/uuid.dart';
import '../widgets/app_icons.dart';
import '../widgets/app_list_row.dart';
import '../widgets/empty_state.dart';
import '../utils/app_theme.dart';

enum HistorySortType {
  date,
  operator,
}

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  String _selectedOperator = 'Tous';
  HistorySortType _sortBy = HistorySortType.date;

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year} '
           '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final historyProvider = Provider.of<HistoryProvider>(context);
    final history = historyProvider.history;
    
    final operators = ['Tous', ...history.map((e) => e.providerName).toSet()];

    final filteredHistory = _selectedOperator == 'Tous'
        ? List<UssdHistory>.from(history)
        : history.where((e) => e.providerName == _selectedOperator).toList();

    if (_sortBy == HistorySortType.operator) {
      filteredHistory.sort((a, b) {
        final cmp = a.providerName.toLowerCase().compareTo(b.providerName.toLowerCase());
        if (cmp != 0) return cmp;
        return b.date.compareTo(a.date);
      });
    } else {
      filteredHistory.sort((a, b) => b.date.compareTo(a.date));
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.history),
        actions: [
          PopupMenuButton<HistorySortType>(
            icon: const Icon(AppIcons.sort),
            tooltip: l10n.sortBy,
            onSelected: (HistorySortType type) {
              setState(() {
                _sortBy = type;
              });
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: HistorySortType.date,
                child: Row(
                  children: [
                    Icon(
                      AppIcons.schedule,
                      color: _sortBy == HistorySortType.date
                          ? Theme.of(context).colorScheme.primary
                          : Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Text(l10n.sortByDate),
                  ],
                ),
              ),
              PopupMenuItem(
                value: HistorySortType.operator,
                child: Row(
                  children: [
                    Icon(
                      AppIcons.sim,
                      color: _sortBy == HistorySortType.operator
                          ? Theme.of(context).colorScheme.primary
                          : Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Text(l10n.sortByOperator),
                  ],
                ),
              ),
            ],
          ),
          IconButton(
            tooltip: l10n.clearHistoryTooltip,
            icon: const Icon(AppIcons.deleteAll),
            onPressed: () async {
              if (!await showAppConfirm(
                context,
                title: l10n.clearHistoryConfirm,
                message: l10n.irreversibleAction,
                confirmLabel: l10n.clearLabel,
                cancelLabel: l10n.cancel,
                destructive: true,
              )) {
                return;
              }
              if (!mounted) return;
              historyProvider.clearHistory();
              setState(() {
                _selectedOperator = 'Tous';
              });
            },
          )
        ],
      ),
      body: Column(
        children: [
          if (history.isNotEmpty)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.sm,
              ),
              child: Row(
                children: operators.map((op) {
                  final isSelected = _selectedOperator == op;
                  return Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.sm),
                    child: ChoiceChip(
                      label: Text(op == 'Tous' ? l10n.allLabel : op),
                      selected: isSelected,
                      onSelected: (selected) {
                        if (selected) {
                          setState(() {
                            _selectedOperator = op;
                          });
                        }
                      },
                    ),
                  );
                }).toList(),
              ),
            ),
          Expanded(
            child: filteredHistory.isEmpty
                ? EmptyState(
                    icon: AppIcons.history,
                    title: _selectedOperator == 'Tous'
                        ? l10n.noHistory
                        : l10n.noHistoryForOperator(_selectedOperator),
                  )
                : ListView.builder(
                    itemCount: filteredHistory.length,
                    itemBuilder: (context, index) {
                      final entry = filteredHistory[index];
                      return Dismissible(
                        key: Key(entry.id),
                        direction: DismissDirection.endToStart,
                        background: Container(
                          color: Theme.of(context).colorScheme.error,
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.xl,
                          ),
                          child: Icon(
                            AppIcons.delete,
                            color: Theme.of(context).colorScheme.onError,
                          ),
                        ),
                        confirmDismiss: (direction) async {
                          return showAppConfirm(
                            context,
                            title: l10n.deleteEntryConfirm,
                            message: l10n.deleteEntryWarning,
                            confirmLabel: l10n.delete,
                            cancelLabel: l10n.cancel,
                            destructive: true,
                          );
                        },
                        onDismissed: (_) {
                          historyProvider.removeHistoryEntry(entry.id);
                        },
                        // Opérateur en sous-titre ; date et code USSD en pied
                        // de ligne, pour garder les trois informations.
                        child: AppListRow(
                          icon: AppIcons.history,
                          title: entry.operationName,
                          subtitle: entry.providerName,
                          footer: Text(
                            '${l10n.historyDate(_formatDate(entry.date))}\n${l10n.historyCode(entry.ussdCode)}',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                ),
                          ),
                          // L'appui relance le code : pas une navigation.
                          showChevron: false,
                          onLongPress: () async {
                            if (!await showAppConfirm(
                              context,
                              title: l10n.deleteEntryConfirm,
                              message: l10n.deleteEntryWarning,
                              confirmLabel: l10n.delete,
                              cancelLabel: l10n.cancel,
                              destructive: true,
                            )) {
                              return;
                            }
                            historyProvider.removeHistoryEntry(entry.id);
                          },
                          onTap: () async {
                            try {
                              final execution = await UssdService.executeUssd(
                                  entry.ussdCode, {});
                              if (execution ==
                                      UssdExecution.copiedForManualDial &&
                                  context.mounted) {
                                // Web : code copié, à composer soi-même.
                                showAppToast(
                                  context,
                                  AppLocalizations.of(context)!
                                      .ussdCopiedForManualDial(entry.ussdCode),
                                  duration: const Duration(seconds: 6),
                                );
                              }
                              historyProvider.addHistoryEntry(UssdHistory(
                                id: const Uuid().v4(),
                                operationName: entry.operationName,
                                providerName: entry.providerName,
                                ussdCode: entry.ussdCode,
                                date: DateTime.now(),
                              ));
                            } catch (e) {
                              if (context.mounted) {
                                showAppToast(context,
                    UssdException.message(AppLocalizations.of(context)!, e));
                              }
                            }
                          },
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
