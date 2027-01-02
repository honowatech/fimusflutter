import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:monitrack/l10n/app_localizations.dart';

import '../providers/expense_provider.dart';
import '../providers/account_provider.dart';
import '../providers/profile_provider.dart';
import '../providers/auth_provider.dart';
import '../models/account.dart';
import '../models/expense.dart';
import '../utils/app_theme.dart';
import '../utils/currency_converter.dart';
import '../utils/formatters.dart';
import '../utils/translation_helper.dart';
import '../widgets/add_account_bottom_sheet.dart';
import '../widgets/amount_text.dart';
import '../widgets/app_feedback.dart';
import '../widgets/app_list_row.dart';
import '../widgets/app_pickers.dart';
import '../widgets/empty_state.dart';
import '../widgets/section_header.dart';
import '../widgets/share_account_dialog.dart';
import 'add_expense_screen.dart';
import 'expense_detail_screen.dart';
import '../services/exchange_rate_service.dart';
import '../widgets/app_icons.dart';

class AccountDetailScreen extends StatefulWidget {
  final String accountId;

  const AccountDetailScreen({super.key, required this.accountId});

  @override
  State<AccountDetailScreen> createState() => _AccountDetailScreenState();
}

class _AccountDetailScreenState extends State<AccountDetailScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  String _periodFilter = 'month'; // 'month', 'last_month', '30days', 'year', 'custom'
  DateTimeRange? _customDateRange;
  String? _categoryFilter;
  String? _contributorFilter;

  /// Taux de change actifs, chargés **une fois pour l'écran** : les agrégats de
  /// période convertissent chaque opération, il est hors de question de relire
  /// le cache à chaque ligne.
  Map<String, double> _rates = const {};

  /// Palette d'identité des pôles de dépense.
  ///
  /// Les teintes claires sont exactement celles d'origine ; en sombre on passe
  /// sur les variantes 300 correspondantes, seules lisibles sur une carte
  /// foncée.
  List<Color> _categoryPalette(ColorScheme scheme) => [
        scheme.tone(light: const Color(0xFF009688), dark: const Color(0xFF4DB6AC)), // teal
        scheme.tone(light: const Color(0xFF3F51B5), dark: const Color(0xFF7986CB)), // indigo
        scheme.tone(light: const Color(0xFFEF6C00), dark: const Color(0xFFFFB74D)), // orange.shade800
        scheme.tone(light: const Color(0xFFC2185B), dark: const Color(0xFFF06292)), // pink.shade700
        scheme.tone(light: const Color(0xFF1976D2), dark: const Color(0xFF64B5F6)), // blue.shade700
        scheme.tone(light: const Color(0xFF673AB7), dark: const Color(0xFF9575CD)), // deepPurple
        scheme.tone(light: const Color(0xFF388E3C), dark: const Color(0xFF81C784)), // green.shade700
        scheme.tone(light: const Color(0xFFFF6F00), dark: const Color(0xFFFFD54F)), // amber.shade900
        scheme.tone(light: const Color(0xFF00838F), dark: const Color(0xFF4DD0E1)), // cyan.shade800
        scheme.tone(light: const Color(0xFFFF5722), dark: const Color(0xFFFF8A65)), // deepOrange
        scheme.tone(light: const Color(0xFF607D8B), dark: const Color(0xFF90A4AE)), // blueGrey
      ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _chargerTaux();
  }

  Future<void> _chargerTaux() async {
    final rates = await ExchangeRateService().getRates();
    if (!mounted) return;
    setState(() => _rates = rates);
  }

  /// Montant d'une opération ramené à la devise du profil, pour les agrégats de
  /// période (totaux, pôles, contributeurs) : un compte peut porter des lignes
  /// antérieures au palier 19 ou saisies dans une autre devise, et une somme de
  /// devises différentes n'a aucun sens.
  double _enDeviseProfil(Expense e, String currency) =>
      CurrencyConverter.convertForDisplay(
        amount: e.amount,
        from: e.currency,
        to: currency,
        activeRates: _rates,
      );

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Color _parseAccountColor(String? colorStr, BuildContext context) {
    if (colorStr == null || colorStr.trim().isEmpty) {
      return Theme.of(context).colorScheme.primaryContainer;
    }
    try {
      String hex = colorStr.trim().replaceAll('#', '');
      if (hex.startsWith('0x') || hex.startsWith('0X')) {
        hex = hex.substring(2);
      }
      if (hex.length == 6) {
        hex = 'FF$hex';
      }
      if (hex.length == 8) {
        return Color(int.parse(hex, radix: 16));
      }
    } catch (_) {}
    return Theme.of(context).colorScheme.primaryContainer;
  }

  DateTimeRange _getRange() {
    final now = DateTime.now();
    switch (_periodFilter) {
      case 'month':
        final start = DateTime(now.year, now.month, 1, 0, 0, 0);
        final end = DateTime(now.year, now.month + 1, 0, 23, 59, 59, 999);
        return DateTimeRange(start: start, end: end);
      case 'last_month':
        final lastMonthYear = now.month == 1 ? now.year - 1 : now.year;
        final lastMonth = now.month == 1 ? 12 : now.month - 1;
        final lastDay = DateTime(lastMonthYear, lastMonth + 1, 0).day;
        return DateTimeRange(
          start: DateTime(lastMonthYear, lastMonth, 1, 0, 0, 0),
          end: DateTime(lastMonthYear, lastMonth, lastDay, 23, 59, 59, 999),
        );
      case '30days':
        final start = DateTime(now.year, now.month, now.day).subtract(const Duration(days: 29));
        final end = DateTime(now.year, now.month, now.day, 23, 59, 59, 999);
        return DateTimeRange(start: start, end: end);
      case 'year':
        final start = DateTime(now.year, 1, 1, 0, 0, 0);
        final end = DateTime(now.year, 12, 31, 23, 59, 59, 999);
        return DateTimeRange(start: start, end: end);
      case 'custom':
        if (_customDateRange != null) return _customDateRange!;
        final start = DateTime(now.year, now.month, 1, 0, 0, 0);
        final end = DateTime(now.year, now.month + 1, 0, 23, 59, 59, 999);
        return DateTimeRange(start: start, end: end);
      default:
        final start = DateTime(now.year, now.month, 1, 0, 0, 0);
        final end = DateTime(now.year, now.month + 1, 0, 23, 59, 59, 999);
        return DateTimeRange(start: start, end: end);
    }
  }

  Future<void> _selectCustomDateRange() async {
    final l10n = AppLocalizations.of(context)!;
    final now = DateTime.now();
    final firstDate = DateTime(now.year - 2, 1, 1);
    final lastDate = DateTime(now.year + 1, 12, 31);

    final defaultStart = DateTime(now.year, now.month, 1);
    final defaultEnd = DateTime(now.year, now.month, now.day);

    final initialStart = _customDateRange?.start ?? defaultStart;
    final initialEnd = _customDateRange?.end ?? defaultEnd;

    final picked = await showDateRangePicker(
      context: context,
      initialDateRange: DateTimeRange(start: initialStart, end: initialEnd),
      firstDate: firstDate,
      lastDate: lastDate,
      helpText: l10n.selectPeriod,
      cancelText: l10n.cancel,
      confirmText: l10n.validate,
    );

    if (picked != null) {
      setState(() {
        _customDateRange = DateTimeRange(
          start: DateTime(picked.start.year, picked.start.month, picked.start.day, 0, 0, 0, 0),
          end: DateTime(picked.end.year, picked.end.month, picked.end.day, 23, 59, 59, 999),
        );
        _periodFilter = 'custom';
      });
    }
  }

  void _showAddTransactionDialog(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    // Forme et fond de la feuille : ceux du thème.
    showModalBottomSheet(
      context: context,
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.sm,
                ),
                child: Text(
                  l10n.newOperation,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              AppListRow(
                icon: AppIcons.arrowUp,
                iconColor: scheme.expense,
                title: l10n.expense,
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => AddExpenseScreen(
                        isIncome: false,
                        initialAccountId: widget.accountId,
                      ),
                    ),
                  );
                },
              ),
              AppListRow(
                icon: AppIcons.arrowDown,
                iconColor: scheme.income,
                title: l10n.income,
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => AddExpenseScreen(
                        isIncome: true,
                        initialAccountId: widget.accountId,
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final textTheme = theme.textTheme;
    final accountProvider = Provider.of<AccountProvider>(context);
    final authProvider = Provider.of<AuthProvider>(context);
    final expenseProvider = Provider.of<ExpenseProvider>(context);
    final currency = Provider.of<ProfileProvider>(context).profile.currency;

    final currentUserId = authProvider.user?['id'];
    final account = accountProvider.accounts.firstWhere(
      (a) => a.id == widget.accountId,
      orElse: () => Account(id: '', name: l10n.unknownAccount, balance: 0.0),
    );

    if (account.id.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.accounts)),
        body: EmptyState(
          icon: AppIcons.account,
          title: l10n.accountNotFound,
        ),
      );
    }

    final isOwner = account.ownerId == null ||
        currentUserId == null ||
        account.ownerId.toString() == currentUserId.toString();

    final accountColor = _parseAccountColor(account.color, context);
    // `accountColor` est la teinte choisie par l'utilisateur : identique en
    // clair et en sombre, aucun jeton `on*` du ColorScheme ne s'y applique. Le
    // contenu posé dessus est donc blanc ou sombre selon sa luminosité (la
    // teinte par défaut, `primaryContainer`, est pâle en thème clair).
    final onAccountColor =
        ThemeData.estimateBrightnessForColor(accountColor) == Brightness.dark
            ? Colors.white
            : const Color(0xFF14181B);
    // Le solde reprend la couleur du compte tant qu'elle contraste avec le
    // fond ; sinon on retombe sur le contenu neutre du thème (teinte trop
    // claire en clair, trop foncée en sombre : cas de la valeur par défaut
    // `primaryContainer`).
    final accountLuminance = accountColor.computeLuminance();
    final balanceColor = scheme.tone(
      light: accountLuminance > 0.5 ? scheme.onSurface : accountColor,
      dark: accountLuminance < 0.25 ? scheme.onSurface : accountColor,
    );

    // All account transactions
    final allAccountTransactions = expenseProvider.expenses.where((e) => e.accountId == widget.accountId).toList();
    allAccountTransactions.sort((a, b) => b.date.compareTo(a.date));

    // Filtered by date range
    final range = _getRange();
    final periodTransactions = allAccountTransactions.where((e) {
      return e.date.isAfter(range.start.subtract(const Duration(milliseconds: 1))) &&
             e.date.isBefore(range.end.add(const Duration(milliseconds: 1)));
    }).toList();

    // Calculate totals for the period
    double periodExpenses = 0.0;
    double periodIncomes = 0.0;
    final Map<String, double> categoryAmounts = {};
    final Map<String, int> categoryCounts = {};
    final Map<String, double> contributorAmounts = {};
    final Map<String, int> contributorCounts = {};

    for (final t in periodTransactions) {
      // Agrégats : chaque ligne est convertie avant d'être additionnée.
      final montant = _enDeviseProfil(t, currency);
      if (t.type == 'income') {
        periodIncomes += montant;
      } else {
        periodExpenses += montant;
        // By Category
        final cat = t.category.isNotEmpty ? t.category : 'Autre';
        categoryAmounts[cat] = (categoryAmounts[cat] ?? 0.0) + montant;
        categoryCounts[cat] = (categoryCounts[cat] ?? 0) + 1;

        // By Contributor
        final contributor = (t.creatorName != null && t.creatorName!.trim().isNotEmpty)
            ? t.creatorName!.trim()
            : (t.creatorId != null && t.creatorId == currentUserId?.toString()
                ? l10n.createdByMe
                : l10n.createdByMember);
        contributorAmounts[contributor] = (contributorAmounts[contributor] ?? 0.0) + montant;
        contributorCounts[contributor] = (contributorCounts[contributor] ?? 0) + 1;
      }
    }

    // Filtered transactions for the "Opérations" tab
    var displayTransactions = periodTransactions;
    if (_categoryFilter != null) {
      displayTransactions = displayTransactions.where((e) => e.category == _categoryFilter).toList();
    }
    if (_contributorFilter != null) {
      displayTransactions = displayTransactions.where((e) {
        final contributor = (e.creatorName != null && e.creatorName!.trim().isNotEmpty)
            ? e.creatorName!.trim()
            : (e.creatorId != null && e.creatorId == currentUserId?.toString()
                ? l10n.createdByMe
                : l10n.createdByMember);
        return contributor == _contributorFilter;
      }).toList();
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(account.name.isNotEmpty ? account.name : l10n.untitled),
        backgroundColor: accountColor,
        foregroundColor: onAccountColor,
        actions: [
          IconButton(
            icon: Icon(isOwner ? AppIcons.share : AppIcons.people),
            onPressed: () async {
              final left = await showShareAccountDialog(context, account, isOwner);
              // Compte quitté : cet écran n'a plus rien à montrer.
              if (left && context.mounted) Navigator.pop(context);
            },
            tooltip: isOwner ? l10n.tooltipShareAccount : l10n.tooltipViewMembers,
          ),
          if (isOwner) ...[
            IconButton(
              icon: const Icon(AppIcons.edit),
              onPressed: () => AddAccountBottomSheet.show(context, existingAccount: account),
              tooltip: l10n.tooltipEditAccount,
            ),
            IconButton(
              icon: const Icon(AppIcons.delete),
              onPressed: () async {
                if (!await showAppConfirm(
                  context,
                  title: l10n.deleteAccountConfirm,
                  message: l10n.irreversibleAction,
                  confirmLabel: l10n.delete,
                  cancelLabel: l10n.cancel,
                  destructive: true,
                )) {
                  return;
                }
                if (!context.mounted) return;
                accountProvider.deleteAccount(account.id);
                Navigator.pop(context);
              },
              tooltip: l10n.tooltipDeleteAccount,
            ),
          ],
        ],
        bottom: TabBar(
          controller: _tabController,
          labelColor: onAccountColor,
          unselectedLabelColor: onAccountColor.withValues(alpha: 0.7),
          indicatorColor: onAccountColor,
          indicatorWeight: 3,
          tabs: [
            Tab(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(AppIcons.list, size: 18),
                  const SizedBox(width: AppSpacing.sm),
                  Text(l10n.tabOperations),
                ],
              ),
            ),
            Tab(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(AppIcons.pieChart, size: 18),
                  const SizedBox(width: AppSpacing.sm),
                  Text(l10n.tabBreakdown),
                ],
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          // Solde du compte Header
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.md,
            ),
            width: double.maxFinite,
            color: accountColor.withValues(alpha: 0.12),
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.accountBalance,
                        style: textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      // Le solde est tenu dans la devise du compte : c'est dans
                      // celle-là qu'il se lit, l'équivalent profil vient dessous.
                      // Réduit plutôt que coupé : la devise doit rester lisible.
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: AmountText(
                          account.balance,
                          currency: MoneyFormatter.label(account.currency, currency),
                          size: AmountSize.large,
                          color: balanceColor,
                          decimalPlaces: 2,
                        ),
                      ),
                      if (MoneyFormatter.isForeign(account.currency, currency))
                        Text(
                          '≈ ${MoneyFormatter.formatConverted(
                            account.balance,
                            rowCurrency: account.currency,
                            profileCurrency: currency,
                            activeRates: _rates,
                          )}',
                          style: textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w500,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
                if (account.isShared) ...[
                  const SizedBox(width: AppSpacing.md),
                  Flexible(
                    flex: 2,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: AppSpacing.xs,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.primaryContainer,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(AppIcons.people, size: 14, color: scheme.onPrimaryContainer),
                          const SizedBox(width: AppSpacing.xs),
                          Flexible(
                            child: Text(
                              isOwner ? l10n.sharedAccountBadge : l10n.sharedByBadge(account.ownerName ?? l10n.unknown),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.labelSmall?.copyWith(
                                color: scheme.onPrimaryContainer,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),

          // Barre de période : sélecteur compact à gauche, bornes à droite.
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.xs,
            ),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: scheme.outlineVariant),
              ),
            ),
            child: Row(
              children: [
                const SizedBox(width: AppSpacing.sm),
                Icon(AppIcons.calendar, size: 16, color: scheme.onSurfaceVariant),
                Expanded(
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: AppSelectPill<String>(
                    value: _periodFilter,
                    title: l10n.selectPeriod,
                    options: [
                      AppSelectOption(value: 'month', label: l10n.periodMonth),
                      AppSelectOption(value: 'last_month', label: l10n.periodLastMonth),
                      AppSelectOption(value: '30days', label: l10n.period30Days),
                      AppSelectOption(value: 'year', label: l10n.periodYear),
                      AppSelectOption(value: 'custom', label: l10n.periodCustom),
                    ],
                    onChanged: (val) async {
                      if (val == 'custom') {
                        await _selectCustomDateRange();
                      } else {
                          setState(() {
                            _periodFilter = val;
                          });
                        }
                      },
                    ),
                  ),
                ),
                if (_periodFilter == 'custom' && _customDateRange != null)
                  InkWell(
                    onTap: _selectCustomDateRange,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      child: Text(
                        '${DateFormat('dd/MM').format(_customDateRange!.start)} - ${DateFormat('dd/MM').format(_customDateRange!.end)}',
                        style: textTheme.labelMedium?.copyWith(
                          color: scheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    child: Text(
                      '${DateFormat('dd/MM').format(range.start)} - ${DateFormat('dd/MM').format(range.end)}',
                      style: textTheme.labelMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // Contenu selon l'onglet sélectionné
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                // TAB 1: LISTE DES OPÉRATIONS
                _buildOperationsTab(displayTransactions, currentUserId, currency, l10n, accountProvider, expenseProvider),

                // TAB 2: SYNTHÈSE & PÔLES (ANALYTIQUE FAMILLE)
                _buildAnalyticsTab(periodExpenses, periodIncomes, categoryAmounts, categoryCounts, contributorAmounts, contributorCounts, currency, l10n),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showAddTransactionDialog(context),
        tooltip: l10n.addOperation,
        child: const Icon(AppIcons.add),
      ),
    );
  }

  // --- WIDGET : ONGLET OPÉRATIONS ---
  Widget _buildOperationsTab(
    List<Expense> transactions,
    dynamic currentUserId,
    String currency,
    AppLocalizations l10n,
    AccountProvider accountProvider,
    ExpenseProvider expenseProvider,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Column(
      children: [
        // Filtres actifs (pôle, membre), retirables d'un geste.
        if (_categoryFilter != null || _contributorFilter != null)
          Container(
            width: double.maxFinite,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.xs,
            ),
            color: scheme.primaryContainer,
            child: Row(
              children: [
                Icon(AppIcons.filter, size: 16, color: scheme.onPrimaryContainer),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  '${l10n.filterLabel} ',
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: scheme.onPrimaryContainer,
                  ),
                ),
                if (_categoryFilter != null)
                  Flexible(
                    child: Padding(
                      padding: const EdgeInsets.only(right: AppSpacing.sm),
                      child: Chip(
                        label: Text(
                          l10n.translateCategory(_categoryFilter!),
                          overflow: TextOverflow.ellipsis,
                        ),
                        deleteIcon: const Icon(AppIcons.close, size: 14),
                        onDeleted: () => setState(() => _categoryFilter = null),
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                  ),
                if (_contributorFilter != null)
                  Flexible(
                    child: Chip(
                      label: Text(
                        _contributorFilter!,
                        overflow: TextOverflow.ellipsis,
                      ),
                      deleteIcon: const Icon(AppIcons.close, size: 14),
                      onDeleted: () => setState(() => _contributorFilter = null),
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
              ],
            ),
          ),

        Expanded(
          child: transactions.isEmpty
              ? EmptyState(
                  icon: AppIcons.receipt,
                  title: l10n.noOperationOnAccount,
                )
              : ListView.separated(
                  // Marge basse : la dernière ligne reste lisible sous le
                  // bouton flottant.
                  padding: const EdgeInsets.only(
                    top: AppSpacing.sm,
                    bottom: 88,
                  ),
                  itemCount: transactions.length,
                  separatorBuilder: (context, index) => const Divider(
                    height: 1,
                    indent: AppSpacing.lg + 40 + AppSpacing.md,
                  ),
                  itemBuilder: (context, index) {
                    final transaction = transactions[index];
                    final isIncome = transaction.type == 'income';
                    final dateFormat = DateFormat('dd/MM/yyyy HH:mm');

                    String subtitleText = '${l10n.translateCategory(transaction.category)} • ${dateFormat.format(transaction.date.toLocal())}';
                    if (transaction.creatorId != null &&
                        transaction.creatorId != currentUserId?.toString() &&
                        transaction.creatorName != null &&
                        transaction.creatorName!.isNotEmpty) {
                      subtitleText = '${l10n.translateCategory(transaction.category)} • ${l10n.createdBy(transaction.creatorName!)} • ${dateFormat.format(transaction.date.toLocal())}';
                    }

                    return AppListRow(
                      icon: isIncome ? AppIcons.arrowDown : AppIcons.arrowUp,
                      iconColor: isIncome ? scheme.income : scheme.expense,
                      title: transaction.title,
                      subtitle: subtitleText,
                      trailing: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          // Opération isolée : dans sa devise de saisie.
                          _operationAmount(transaction, currency),
                          if (MoneyFormatter.isForeign(transaction.currency, currency))
                            Text(
                              '≈ ${MoneyFormatter.formatConverted(
                                transaction.amount,
                                rowCurrency: transaction.currency,
                                profileCurrency: currency,
                                activeRates: _rates,
                              )}',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => ExpenseDetailScreen(expense: transaction),
                          ),
                        );
                      },
                      onLongPress: () => _showExpenseActionBottomSheet(context, transaction),
                    );
                  },
                ),
        ),
      ],
    );
  }

  /// Montant signé d'une opération, dans sa devise de saisie : `+` vert pour
  /// une entrée, `-` rouge pour une dépense.
  Widget _operationAmount(Expense transaction, String currency) {
    final isIncome = transaction.type == 'income';
    return AmountText(
      isIncome ? transaction.amount : -transaction.amount,
      currency: MoneyFormatter.label(transaction.currency, currency),
      tone: isIncome ? AmountTone.income : AmountTone.expense,
      signed: true,
      decimalPlaces: 2,
    );
  }

  Future<void> _confirmDeleteExpense(BuildContext context, Expense transaction) async {
    final l10n = AppLocalizations.of(context)!;
    final expenseProvider = Provider.of<ExpenseProvider>(context, listen: false);
    final accountProvider = Provider.of<AccountProvider>(context, listen: false);
    final messenger = ScaffoldMessenger.of(context);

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
    // Suppression et réajustement du solde en une écriture, dans la
    // devise de l'opération : le provider refuse tout si le taux
    // manque plutôt que d'écrire un solde faux.
    final result = await expenseProvider.deleteExpenseAndAdjustBalance(
      transaction,
      accountProvider: accountProvider,
    );
    if (!mounted || result.isSuccess) return;
    // Refus : rien n'a été supprimé, l'opération est toujours dans
    // la liste — on l'annonce au lieu de laisser croire au succès.
    messenger.showAppToast(
      result.isRateUnavailable
          ? l10n.balanceRateUnavailable(
              result.missingFrom ?? '?',
              result.missingTo ?? '?',
            )
          : l10n.operationNotFound,
      kind: AppToastKind.error,
    );
  }

  void _showExpenseActionBottomSheet(BuildContext context, Expense transaction) {
    final l10n = AppLocalizations.of(context)!;
    final isIncome = transaction.type == 'income';
    final currency = Provider.of<ProfileProvider>(context, listen: false).profile.currency;
    final scheme = Theme.of(context).colorScheme;

    showModalBottomSheet(
      context: context,
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Poignée
                Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: scheme.outlineVariant,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                ),
                // Rappel de l'opération concernée
                AppListRow(
                  icon: isIncome ? AppIcons.arrowDown : AppIcons.arrowUp,
                  iconColor: isIncome ? scheme.income : scheme.expense,
                  title: transaction.title,
                  subtitle:
                      '${l10n.translateCategory(transaction.category)} • ${transaction.date.toLocal().formatDayMonthYear()}',
                  trailing: _operationAmount(transaction, currency),
                ),
                const Divider(height: 1),
                // Option Modifier
                AppListRow(
                  icon: AppIcons.edit,
                  title: l10n.modify,
                  subtitle: isIncome ? l10n.editIncome : l10n.editExpense,
                  showChevron: false,
                  onTap: () {
                    Navigator.pop(ctx);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => AddExpenseScreen(
                          expenseToEdit: transaction,
                          isIncome: isIncome,
                        ),
                      ),
                    );
                  },
                ),
                // Option Supprimer
                AppListRow(
                  icon: AppIcons.delete,
                  title: l10n.delete,
                  subtitle: l10n.deleteEntryConfirm,
                  destructive: true,
                  showChevron: false,
                  onTap: () {
                    Navigator.pop(ctx);
                    _confirmDeleteExpense(context, transaction);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // --- WIDGET : ONGLET SYNTHÈSE & PÔLES ---
  Widget _buildAnalyticsTab(
    double periodExpenses,
    double periodIncomes,
    Map<String, double> categoryAmounts,
    Map<String, int> categoryCounts,
    Map<String, double> contributorAmounts,
    Map<String, int> contributorCounts,
    String currency,
    AppLocalizations l10n,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final textTheme = theme.textTheme;
    final palette = _categoryPalette(scheme);
    // Les agrégats sont déjà ramenés à la devise du profil ligne à ligne.
    final currencyLabel = MoneyFormatter.label(currency, currency);
    final rowTitleStyle = textTheme.bodyMedium?.copyWith(
      fontWeight: FontWeight.w600,
    );
    final rowAmountStyle = textTheme.bodyMedium?.copyWith(
      fontWeight: FontWeight.w600,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final rowHintStyle = textTheme.labelSmall?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    if (periodExpenses == 0 && periodIncomes == 0) {
      return EmptyState(
        icon: AppIcons.analytics,
        title: l10n.noExpenseInPeriod,
      );
    }

    // Sort categories by amount descending
    final sortedCategories = categoryAmounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    // Sort contributors by amount descending
    final sortedContributors = contributorAmounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return SingleChildScrollView(
      // Marge basse : le contenu reste lisible sous le bouton flottant.
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        88,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Synthèse chiffrée
          Row(
            children: [
              Expanded(
                child: _summaryTile(
                  label: l10n.totalExpenses,
                  amount: periodExpenses,
                  tone: AmountTone.expense,
                  currencyLabel: currencyLabel,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: _summaryTile(
                  label: l10n.totalIncomes,
                  amount: periodIncomes,
                  tone: AmountTone.income,
                  currencyLabel: currencyLabel,
                ),
              ),
            ],
          ),

          // 2. Répartition par pôle de dépenses (catégories)
          SectionHeader(
            l10n.spendingByPole,
            actionLabel: _categoryFilter != null ? l10n.filterAll : null,
            onAction: () => setState(() => _categoryFilter = null),
          ),

          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: Column(
                children: [
                  if (sortedCategories.isEmpty)
                    EmptyState(
                      compact: true,
                      icon: AppIcons.analytics,
                      title: l10n.noExpenseInPeriod,
                    ),
                  ...sortedCategories.asMap().entries.map((entry) {
                    final index = entry.key;
                    final catName = entry.value.key;
                    final amount = entry.value.value;
                    final percentage = periodExpenses > 0 ? (amount / periodExpenses) * 100 : 0.0;
                    final count = categoryCounts[catName] ?? 0;
                    final color = palette[index % palette.length];
                    final isSelected = _categoryFilter == catName;

                    return InkWell(
                      onTap: () {
                        setState(() {
                          _categoryFilter = isSelected ? null : catName;
                          _tabController.animateTo(0); // Switch to transactions tab
                        });
                      },
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                      child: Container(
                        padding: const EdgeInsets.all(AppSpacing.sm),
                        decoration: BoxDecoration(
                          color: isSelected ? scheme.primaryContainer : Colors.transparent,
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 12,
                                  height: 12,
                                  decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(
                                  child: Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          l10n.translateCategory(catName),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: rowTitleStyle,
                                        ),
                                      ),
                                      const SizedBox(width: AppSpacing.xs),
                                      Text('($count)', style: rowHintStyle),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Text(
                                  '${MoneyFormatter.formatConverted(
                                    amount,
                                    rowCurrency: currency,
                                    profileCurrency: currency,
                                    activeRates: _rates,
                                  )} (${percentage.toStringAsFixed(1)}%)',
                                  style: rowAmountStyle,
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(AppRadius.sm),
                              child: LinearProgressIndicator(
                                value: percentage / 100,
                                minHeight: 6,
                                backgroundColor: scheme.surfaceContainerHighest,
                                valueColor: AlwaysStoppedAnimation<Color>(color),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),

          // 3. Répartition par contributeur / membre de la famille
          if (sortedContributors.isNotEmpty) ...[
            SectionHeader(
              l10n.spendingByMember,
              actionLabel: _contributorFilter != null ? l10n.filterAll : null,
              onAction: () => setState(() => _contributorFilter = null),
            ),

            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.sm),
                child: Column(
                  children: [
                    ...sortedContributors.asMap().entries.map((entry) {
                      final contributorName = entry.value.key;
                      final amount = entry.value.value;
                      final percentage = periodExpenses > 0 ? (amount / periodExpenses) * 100 : 0.0;
                      final count = contributorCounts[contributorName] ?? 0;
                      final isSelected = _contributorFilter == contributorName;

                      return InkWell(
                        onTap: () {
                          setState(() {
                            _contributorFilter = isSelected ? null : contributorName;
                            _tabController.animateTo(0); // Switch to transactions tab
                          });
                        },
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        child: Container(
                          padding: const EdgeInsets.all(AppSpacing.sm),
                          decoration: BoxDecoration(
                            color: isSelected ? scheme.primaryContainer : Colors.transparent,
                            borderRadius: BorderRadius.circular(AppRadius.sm),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  CircleAvatar(
                                    radius: 14,
                                    backgroundColor: scheme.primary.withValues(alpha: 0.12),
                                    child: Text(
                                      contributorName.isNotEmpty ? contributorName[0].toUpperCase() : '?',
                                      style: textTheme.labelSmall?.copyWith(
                                        fontWeight: FontWeight.w600,
                                        color: scheme.primary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                  Expanded(
                                    child: Text(
                                      contributorName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: rowTitleStyle,
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                  Text(
                                    '${MoneyFormatter.formatConverted(
                                      amount,
                                      rowCurrency: currency,
                                      profileCurrency: currency,
                                      activeRates: _rates,
                                    )} (${percentage.toStringAsFixed(1)}%)',
                                    style: rowAmountStyle,
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(AppRadius.sm),
                                child: LinearProgressIndicator(
                                  value: percentage / 100,
                                  minHeight: 6,
                                  backgroundColor: scheme.surfaceContainerHighest,
                                  valueColor: AlwaysStoppedAnimation<Color>(scheme.primary),
                                ),
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Align(
                                alignment: Alignment.centerRight,
                                child: Text(
                                  l10n.operationsCount(count),
                                  style: rowHintStyle,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Cartouche de synthèse : libellé discret et total de la période.
  Widget _summaryTile({
    required String label,
    required double amount,
    required AmountTone tone,
    required String currencyLabel,
  }) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: AmountText(
                amount,
                currency: currencyLabel,
                tone: tone,
                decimalPlaces: 2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
