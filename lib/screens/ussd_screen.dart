import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:monitrack/l10n/app_localizations.dart';
import '../providers/ussd_provider.dart';
import '../models/ussd_operation.dart';
import '../models/operator.dart';
import '../services/ussd_service.dart';
import 'operation_screen.dart';
import 'history_screen.dart';
import 'add_operator_screen.dart';
import 'add_operation_screen.dart';
import '../providers/profile_provider.dart';
import '../widgets/searchable_country_dropdown.dart';
import '../utils/ussd_formatter.dart';
import '../utils/countries_data.dart';
import 'package:uuid/uuid.dart';
import '../providers/history_provider.dart';
import '../models/ussd_history.dart';
import '../utils/translation_helper.dart';
import '../utils/app_theme.dart';
import '../widgets/app_feedback.dart';
import '../widgets/app_icons.dart';
import '../widgets/app_list_row.dart';
import '../widgets/empty_state.dart';
import '../widgets/skeleton.dart';
import '../widgets/submit_on_enter.dart';

class UssdScreen extends StatefulWidget {
  static final GlobalKey<UssdScreenState> globalKey =
      GlobalKey<UssdScreenState>();

  const UssdScreen({super.key});

  @override
  State<UssdScreen> createState() => UssdScreenState();
}

class UssdScreenState extends State<UssdScreen> {
  bool _isEditing = false;
  bool _isLoadingReference = false;

  @override
  void initState() {
    super.initState();
    // Déclencher le chargement des USSD de référence pour le pays courant
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _triggerReferenceLoad();
    });
  }

  Future<void> _triggerReferenceLoad() async {
    final profileProvider = context.read<ProfileProvider>();
    final provider = context.read<UssdProvider>();
    final country = profileProvider.profile.country;
    if (country != 'Tous' && country.isNotEmpty) {
      final hasLocalOperators = provider.operators.any(
        (op) => op.country.toLowerCase() == country.toLowerCase(),
      );
      if (!hasLocalOperators) {
        setState(() => _isLoadingReference = true);
      }
      await provider.refreshCountryUssd(country);
      if (mounted) setState(() => _isLoadingReference = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final provider = Provider.of<UssdProvider>(context);
    final profileProvider = Provider.of<ProfileProvider>(context);
    final _selectedCountry = profileProvider.profile.country;
    final allOperators = provider.operators;
    final colorScheme = Theme.of(context).colorScheme;

    if (allOperators.isEmpty) {
      return Scaffold(
        appBar: AppBar(
          actions: [
            IconButton(
              icon: const Icon(AppIcons.history),
              tooltip: l10n.history,
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const HistoryScreen()),
                );
              },
            ),
          ],
        ),
        body: RefreshIndicator(
          onRefresh: () async {
            await context.read<UssdProvider>().loadData();
          },
          child: LayoutBuilder(
            builder: (context, constraints) => ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                SizedBox(
                  height: constraints.maxHeight,
                  child: _isLoadingReference
                      // Chargement de la page : squelette de liste plutôt
                      // qu'une roue.
                      ? SingleChildScrollView(
                          physics: const NeverScrollableScrollPhysics(),
                          padding: const EdgeInsets.only(top: AppSpacing.lg),
                          child: Column(
                            children: [
                              Text(
                                l10n.ussdLoadingCodes,
                                textAlign: TextAlign.center,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              const SkeletonList(count: 5),
                            ],
                          ),
                        )
                      : EmptyState(
                          icon: AppIcons.sim,
                          title: l10n.ussdNoOperatorAvailable,
                          message: l10n.ussdSelectCountryOrAddOperator,
                          actionLabel: l10n.addOperator,
                          actionIcon: AppIcons.add,
                          onAction: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const AddOperatorScreen(),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    // Filter operators by country
    final filteredOperators = _selectedCountry == 'Tous'
        ? List<TelecomOperator>.from(allOperators)
        : allOperators.where((op) => op.country == _selectedCountry).toList();

    // Sort operators by Country, then by Name
    filteredOperators.sort((a, b) {
      final countryA = a.country.toLowerCase();
      final countryB = b.country.toLowerCase();
      final countryCmp = countryA.compareTo(countryB);
      if (countryCmp != 0) return countryCmp;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });

    return DefaultTabController(
      key: ValueKey('${_selectedCountry}_${filteredOperators.length}'),
      length: filteredOperators.length + 1,
      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: 40,
          actions: [
            IconButton(
              icon: Icon(_isEditing ? AppIcons.check : AppIcons.edit),
              tooltip: _isEditing ? l10n.finishReorder : l10n.reorderOperations,
              onPressed: () {
                setState(() {
                  _isEditing = !_isEditing;
                });
              },
            ),
            IconButton(
              icon: const Icon(AppIcons.history),
              tooltip: l10n.history,
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const HistoryScreen()),
                );
              },
            ),
          ],
          bottom: TabBar(
            isScrollable: true,
            tabs: [
              ...filteredOperators.map(
                (op) => Tab(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_isEditing) ...[
                        IconButton(
                          tooltip: l10n.delete,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          icon: Icon(
                            AppIcons.delete,
                            size: 18,
                            color: colorScheme.error,
                          ),
                          onPressed: () =>
                              _confirmDeleteOperator(context, provider, op),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                      ],
                      Text(op.name),
                      if (_isEditing) ...[
                        const SizedBox(width: AppSpacing.sm),
                        IconButton(
                          tooltip: l10n.modify,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          icon: Icon(
                            AppIcons.edit,
                            size: 14,
                            color: colorScheme.onSurfaceVariant,
                          ),
                          onPressed: () =>
                              _editOperatorDialog(context, provider, op),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              Tab(
                icon: Icon(
                  AppIcons.add,
                  semanticLabel: l10n.addOperator,
                ),
              ),
            ],
            tabAlignment: TabAlignment.start,
          ),
        ),
        body: TabBarView(
          children: [
            ...filteredOperators.map(
              (op) =>
                  UssdProviderList(operatorId: op.id, isEditing: _isEditing),
            ),
            Builder(
              builder: (context) {
                return RefreshIndicator(
                  onRefresh: () async {
                    await context.read<UssdProvider>().loadData();
                  },
                  child: LayoutBuilder(
                    builder: (context, constraints) => ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        SizedBox(
                          height: constraints.maxHeight,
                          child: EmptyState(
                            icon: AppIcons.sim,
                            title: l10n.addOperator,
                            message: l10n.ussdAddOperatorSubtitle,
                            actionLabel: l10n.addOperator,
                            actionIcon: AppIcons.add,
                            onAction: () => _showAddOperatorDialog(
                              context,
                              provider,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  void handleFabPress() {
    final provider = Provider.of<UssdProvider>(context, listen: false);
    showAddOperationOptions(context, provider);
  }

  void _editOperatorDialog(
    BuildContext context,
    UssdProvider provider,
    TelecomOperator operator,
  ) {
    final l10n = AppLocalizations.of(context)!;
    String name = operator.name;
    String phone = operator.userPhoneNumber ?? '';
    String country = operator.country;

    showDialog(
      context: context,
      builder: (ctx) => SubmitDialogOnEnter(
        child: AlertDialog(
        title: Text(l10n.editOperator),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              initialValue: operator.name,
              onChanged: (val) => name = val,
              decoration: InputDecoration(labelText: l10n.operatorName),
            ),
            const SizedBox(height: AppSpacing.lg),
            TextFormField(
              initialValue: operator.userPhoneNumber,
              keyboardType: TextInputType.phone,
              onChanged: (val) => phone = val,
              decoration: InputDecoration(labelText: l10n.yourPhoneNumber),
            ),
            const SizedBox(height: AppSpacing.lg),
            SearchableCountryDropdown<String>(
              countries: CountriesData.countries,
              initialValue: country,
              labelBuilder: (c) => c['name'] ?? '',
              valueBuilder: (c) => c['name'] ?? '',
              decoration: InputDecoration(labelText: l10n.country),
              onChanged: (val) => country = val ?? '',
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () {
              provider.updateOperator(
                TelecomOperator(
                  id: operator.id,
                  name: name.trim().isEmpty ? operator.name : name.trim(),
                  userPhoneNumber: phone.trim().isEmpty ? null : phone.trim(),
                  country: country.trim().isEmpty
                      ? operator.country
                      : country.trim(),
                ),
              );
              Navigator.pop(ctx);
            },
            child: Text(l10n.save),
          ),
        ],
      ),
      ),
    );
  }

  Future<void> _confirmDeleteOperator(
    BuildContext context,
    UssdProvider provider,
    TelecomOperator operator,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showAppConfirm(
      context,
      title: l10n.deleteOperator,
      message: l10n.deleteOperatorConfirm(operator.name),
      confirmLabel: l10n.delete,
      destructive: true,
    );
    if (!confirmed) return;
    provider.deleteOperator(operator.id);
  }

  void _showAddOperatorDialog(BuildContext context, UssdProvider provider) {
    final l10n = AppLocalizations.of(context)!;
    final formKey = GlobalKey<FormState>();
    String name = '';
    String phone = '';
    String country = 'Cameroun';

    showDialog(
      context: context,
      builder: (ctx) => SubmitDialogOnEnter(
        child: AlertDialog(
        title: Text(l10n.addOperator),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                decoration: InputDecoration(labelText: l10n.operatorName),
                validator: (val) =>
                    val == null || val.isEmpty ? l10n.required : null,
                onSaved: (val) => name = val!.trim(),
              ),
              const SizedBox(height: AppSpacing.lg),
              TextFormField(
                decoration: InputDecoration(
                  labelText: '${l10n.yourPhoneNumber} (${l10n.optionalLabel})',
                ),
                keyboardType: TextInputType.phone,
                onSaved: (val) => phone = val!.trim(),
              ),
              const SizedBox(height: AppSpacing.lg),
              SearchableCountryDropdown<String>(
                countries: CountriesData.countries,
                initialValue: country,
                labelBuilder: (c) => c['name'] ?? '',
                valueBuilder: (c) => c['name'] ?? '',
                decoration: InputDecoration(labelText: l10n.country),
                validator: (val) =>
                    val == null || val.isEmpty ? l10n.required : null,
                onSaved: (val) => country = val!.trim(),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                formKey.currentState!.save();
                final id = 'op_${DateTime.now().millisecondsSinceEpoch}';
                provider.addOperator(
                  TelecomOperator(
                    id: id,
                    name: name,
                    userPhoneNumber: phone.isEmpty ? null : phone,
                    country: country,
                  ),
                );
                Navigator.pop(ctx);
              }
            },
            child: Text(l10n.save),
          ),
        ],
      ),
      ),
    );
  }

  void showAddOperationOptions(BuildContext context, UssdProvider provider) {
    final l10n = AppLocalizations.of(context)!;
    final operators = provider.operators;

    showModalBottomSheet(
      context: context,
      builder: (context) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                  ),
                  child: Text(
                    l10n.addUssdCodeFor,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                if (operators.isEmpty)
                  EmptyState(
                    icon: AppIcons.sim,
                    title: l10n.noOperatorAvailable,
                    compact: true,
                  ),
                ...operators.map(
                  (op) => AppListRow(
                    icon: AppIcons.sim,
                    title: op.name,
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => AddOperationScreen(operatorId: op.id),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class UssdProviderList extends StatelessWidget {
  final String operatorId;
  final bool isEditing;

  const UssdProviderList({
    super.key,
    required this.operatorId,
    required this.isEditing,
  });

  void _showEditOperationDialog(
    BuildContext context,
    UssdProvider provider,
    UssdOperation op,
  ) {
    final l10n = AppLocalizations.of(context)!;
    String name = op.name;
    String template = op.defaultTemplate;

    showDialog(
      context: context,
      builder: (ctx) => SubmitDialogOnEnter(
        child: AlertDialog(
        title: Text(l10n.editOperation),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              initialValue: op.name,
              decoration: InputDecoration(labelText: l10n.operationName),
              onChanged: (val) => name = val,
            ),
            const SizedBox(height: AppSpacing.lg),
            TextFormField(
              initialValue: op.defaultTemplate,
              decoration: InputDecoration(labelText: l10n.ussdCodeExample),
              autovalidateMode: AutovalidateMode.onUserInteraction,
              validator: (val) => UssdFormatter.isDialable(val ?? '')
                  ? null
                  : l10n.ussdCodeInvalid,
              onChanged: (val) => template = val,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () {
              if (name.trim().isNotEmpty &&
                  UssdFormatter.isDialable(template)) {
                provider.updateOperationDetails(
                  op.id,
                  name.trim(),
                  template.trim(),
                );
                Navigator.pop(ctx);
              }
            },
            child: Text(l10n.save),
          ),
        ],
      ),
      ),
    );
  }

  Future<void> _confirmDeleteOperation(
    BuildContext context,
    UssdProvider provider,
    UssdOperation op,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showAppConfirm(
      context,
      title: l10n.deleteOperation,
      message: l10n.deleteOperationConfirm(l10n.translateUssdAction(op.name)),
      confirmLabel: l10n.delete,
      destructive: true,
    );
    if (!confirmed) return;
    provider.deleteOperation(op.id);
  }

  int _getAgentOpWeight(UssdOperation op) {
    final lowerCat = op.category.toLowerCase();
    final lowerName = op.name.toLowerCase();

    if (lowerCat.contains('dépôt') ||
        lowerCat.contains('depot') ||
        lowerName.contains('dépôt') ||
        lowerName.contains('depot') ||
        lowerName.contains('cash-in')) {
      return 0;
    }
    if (lowerCat.contains('retrait') ||
        lowerName.contains('retrait') ||
        lowerName.contains('cash-out')) {
      return 1;
    }
    if (lowerName.contains('solde') ||
        lowerName.contains('flotte') ||
        lowerName.contains('uv')) {
      return 2;
    }
    if (lowerCat.contains('marchand') || lowerName.contains('marchand')) {
      return 3;
    }
    if (lowerCat.contains('transfert') || lowerName.contains('transfer')) {
      return 4;
    }
    return 5;
  }

  Widget _buildCard(
    BuildContext context,
    UssdProvider provider,
    UssdOperation op,
  ) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    IconData iconData = AppIcons.device;
    Color iconColor = colorScheme.primary;

    final lowerCat = op.category.toLowerCase();
    final lowerName = op.name.toLowerCase();

    // Teintes de catégorie : jetons sémantiques du thème, lisibles en clair
    // comme en sombre. La pastille est dessinée par `AppListRow`.
    if (lowerCat.contains('dépôt') ||
        lowerCat.contains('depot') ||
        lowerName.contains('dépôt') ||
        lowerName.contains('depot') ||
        lowerName.contains('cash-in')) {
      iconData = AppIcons.arrowDown;
      iconColor = colorScheme.success;
    } else if (lowerCat.contains('retrait') ||
        lowerName.contains('retrait') ||
        lowerName.contains('cash-out')) {
      iconData = AppIcons.arrowUp;
      iconColor = colorScheme.warning;
    } else if (lowerCat.contains('marchand') ||
        lowerName.contains('marchand')) {
      iconData = AppIcons.productsSelected;
      // Pas de jeton sémantique pour le violet : teinte figée, variante
      // pastel en sombre pour rester lisible sur surface foncée.
      iconColor = colorScheme.tone(
        light: const Color(0xFF9C27B0),
        dark: const Color(0xFFD0BCFF),
      );
    } else if (lowerCat.contains('solde') || lowerName.contains('solde')) {
      iconData = AppIcons.expensesSelected;
      iconColor = colorScheme.info;
    }

    final bool isOpEnabled = op.isEnabled;

    final bool isHidden = !isOpEnabled && isEditing;

    return Card(
      key: ValueKey(op.id),
      margin: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.xs,
      ),
      // Une opération masquée se distingue par un fond atténué, sans ombre.
      color: isHidden ? colorScheme.surfaceContainerLow : null,
      child: AppListRow(
        icon: iconData,
        iconColor: isOpEnabled ? iconColor : colorScheme.onSurfaceVariant,
        title: l10n.translateUssdAction(op.name),
        subtitle: op.activeTemplate,
        // En mode édition, les commandes passent sous le texte pour laisser
        // toute la largeur au nom de l'opération.
        footer: isEditing
            ? Row(
                children: [
                  if (isHidden)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                      child: Text(
                        l10n.ussdHiddenBadge,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: colorScheme.onSurface,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                    ),
                  const Spacer(),
                  Tooltip(
                    message: isOpEnabled
                        ? l10n.ussdHideOperation
                        : l10n.ussdShowOperation,
                    child: Switch(
                      value: isOpEnabled,
                      onChanged: (val) {
                        provider.toggleOperationEnabled(op.id, val);
                      },
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.delete,
                    icon: Icon(
                      AppIcons.delete,
                      color: colorScheme.error,
                    ),
                    onPressed: () =>
                        _confirmDeleteOperation(context, provider, op),
                  ),
                ],
              )
            : null,
        trailing: isEditing
            ? Icon(
                AppIcons.swapVertical,
                color: colorScheme.onSurfaceVariant,
              )
            : null,
        onLongPress: isEditing
            ? null
            : () => _showEditOperationDialog(context, provider, op),
        onTap: isEditing
            ? () => _showEditOperationDialog(context, provider, op)
            : () async {
                if (op.requiredFields.isEmpty) {
                  try {
                    final execution =
                        await UssdService.executeUssd(op.activeTemplate, {});
                    if (execution == UssdExecution.copiedForManualDial &&
                        context.mounted) {
                      // Web : code copié, à composer soi-même.
                      showAppToast(
                        context,
                        AppLocalizations.of(context)!
                            .ussdCopiedForManualDial(op.activeTemplate),
                        duration: const Duration(seconds: 6),
                      );
                    }
                    if (!context.mounted) return;

                    final historyProvider = Provider.of<HistoryProvider>(
                      context,
                      listen: false,
                    );
                    final operatorObj = provider.getOperatorById(operatorId);
                    final providerName = operatorObj?.name ?? operatorId;

                    historyProvider.addHistoryEntry(
                      UssdHistory(
                        id: const Uuid().v4(),
                        operationName: op.name,
                        providerName: providerName,
                        ussdCode: op.activeTemplate,
                        date: DateTime.now(),
                      ),
                    );
                  } catch (e) {
                    if (context.mounted) {
                      showAppToast(context,
                    UssdException.message(AppLocalizations.of(context)!, e));
                    }
                  }
                } else {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => OperationScreen(operation: op),
                    ),
                  );
                }
              },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final provider = Provider.of<UssdProvider>(context);
    final profileProvider = Provider.of<ProfileProvider>(context);
    final isProfessionnel = profileProvider.profile.isProfessionnel;

    List<UssdOperation> operations = provider.getOperationsForProvider(
      operatorId,
    );
    if (!isEditing) {
      // En mode affichage normal, masquer les opérations désactivées
      operations = operations.where((op) => op.isEnabled == true).toList();
    }
    if (!isProfessionnel) {
      // Pour les particuliers, masquer les opérations spécifiques aux agents
      operations =
          operations.where((op) => op.isAgentOperation != true).toList();
    } else if (!isEditing) {
      // Pour les professionnels / agents, afficher toutes les opérations et prioriser les opérations agent
      operations = List<UssdOperation>.from(operations);
      operations.sort((a, b) {
        final weightA = _getAgentOpWeight(a);
        final weightB = _getAgentOpWeight(b);
        return weightA.compareTo(weightB);
      });
    }

    if (operations.isEmpty) {
      return RefreshIndicator(
        onRefresh: () async {
          await provider.loadData();
        },
        child: LayoutBuilder(
          builder: (context, constraints) => ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              SizedBox(
                height: constraints.maxHeight,
                child: EmptyState(title: l10n.noOperationForOperator),
              ),
            ],
          ),
        ),
      );
    }

    if (isEditing) {
      return RefreshIndicator(
        onRefresh: () async {
          await provider.loadData();
        },
        child: ReorderableListView(
          physics: const AlwaysScrollableScrollPhysics(),
          onReorder: (oldIndex, newIndex) {
            provider.reorderOperations(operatorId, oldIndex, newIndex);
          },
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
          children: operations
              .map((op) => _buildCard(context, provider, op))
              .toList(),
        ),
      );
    } else {
      return RefreshIndicator(
        onRefresh: () async {
          await provider.loadData();
        },
        child: ListView.builder(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
          itemCount: operations.length,
          itemBuilder: (context, index) {
            return _buildCard(context, provider, operations[index]);
          },
        ),
      );
    }
  }
}
