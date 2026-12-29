import 'package:flutter/material.dart';
import 'package:monitrack/l10n/app_localizations.dart';
import '../utils/app_theme.dart';
import 'app_icons.dart';
import 'app_list_row.dart';
import 'empty_state.dart';

class SearchableCountryDropdown<T> extends FormField<T> {
  final List<Map<String, dynamic>> countries;
  final String Function(Map<String, dynamic> item) labelBuilder;
  final T Function(Map<String, dynamic> item) valueBuilder;
  final void Function(T? value)? onChanged;
  final String hint;
  final InputDecoration decoration;

  SearchableCountryDropdown({
    super.key,
    required this.countries,
    required this.labelBuilder,
    required this.valueBuilder,
    this.onChanged,
    super.initialValue,
    super.onSaved,
    super.validator,
    this.hint = 'Sélectionnez un pays',
    this.decoration = const InputDecoration(),
  }) : super(
          builder: (FormFieldState<T> state) {
            final l10n = AppLocalizations.of(state.context);
            final theme = Theme.of(state.context);
            
            // Find current item matching the value
            Map<String, dynamic>? selectedItem;
            try {
              selectedItem = countries.firstWhere(
                (item) => valueBuilder(item) == state.value,
              );
            } catch (_) {
              selectedItem = null;
            }

            final flag = selectedItem != null ? (selectedItem['flag'] as String? ?? '') : '';
            final name = selectedItem != null ? (selectedItem['name'] as String? ?? '') : '';

            void showSearchDialog() {
              showDialog(
                context: state.context,
                builder: (context) {
                  return _CountrySearchDialog<T>(
                    countries: countries,
                    labelBuilder: labelBuilder,
                    valueBuilder: valueBuilder,
                    initialValue: state.value,
                    onSelected: (val) {
                      state.didChange(val);
                      if (onChanged != null) {
                        onChanged(val);
                      }
                    },
                  );
                },
              );
            }

            final inputDecoration = decoration.copyWith(
              errorText: state.errorText,
              suffixIcon: const Icon(AppIcons.expand),
            );

            return InkWell(
              onTap: showSearchDialog,
              borderRadius: BorderRadius.circular(AppRadius.md),
              child: InputDecorator(
                decoration: inputDecoration,
                isEmpty: state.value == null || (state.value is String && (state.value as String).isEmpty),
                child: (state.value == null || (state.value is String && (state.value as String).isEmpty))
                    ? Text(
                        hint == 'Sélectionnez un pays' && l10n != null ? l10n.onboardingStep2 : hint,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.hintColor,
                        ),
                      )
                    : Row(
                        children: [
                          if (flag.isNotEmpty) ...[
                            Text(flag, style: theme.textTheme.titleMedium),
                            const SizedBox(width: AppSpacing.sm),
                          ],
                          Expanded(
                            child: Text(
                              name,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodyMedium,
                            ),
                          ),
                        ],
                      ),
              ),
            );
          },
        );
}

class _CountrySearchDialog<T> extends StatefulWidget {
  final List<Map<String, dynamic>> countries;
  final String Function(Map<String, dynamic> item) labelBuilder;
  final T Function(Map<String, dynamic> item) valueBuilder;
  final T? initialValue;
  final ValueChanged<T> onSelected;

  const _CountrySearchDialog({
    super.key,
    required this.countries,
    required this.labelBuilder,
    required this.valueBuilder,
    required this.initialValue,
    required this.onSelected,
  });

  @override
  State<_CountrySearchDialog<T>> createState() => _CountrySearchDialogState<T>();
}

class _CountrySearchDialogState<T> extends State<_CountrySearchDialog<T>> {
  late List<Map<String, dynamic>> _filteredCountries;
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _filteredCountries = widget.countries;
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    final query = _searchController.text.toLowerCase().trim();
    setState(() {
      if (query.isEmpty) {
        _filteredCountries = widget.countries;
      } else {
        _filteredCountries = widget.countries.where((item) {
          final name = (item['name'] as String? ?? '').toLowerCase();
          final code = (item['code'] as String? ?? '').toLowerCase();
          return name.contains(query) || code.contains(query);
        }).toList();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final media = MediaQuery.of(context);

    // Forme du dialogue : celle du thème (`dialogTheme`).
    return Dialog(
      child: Container(
        constraints: BoxConstraints(
          maxHeight: media.size.height * 0.7,
          maxWidth: 400,
        ),
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  l10n.country,
                  style: theme.textTheme.titleMedium,
                ),
                IconButton(
                  tooltip: l10n.close,
                  icon: const Icon(AppIcons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: l10n.searchCountryHint,
                prefixIcon: const Icon(AppIcons.search),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        tooltip: l10n.clearSearch,
                        icon: const Icon(AppIcons.close),
                        onPressed: () {
                          _searchController.clear();
                        },
                      )
                    : null,
                // Bordure et rayon : ceux du thème des champs.
                isDense: true,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Expanded(
              child: _filteredCountries.isEmpty
                  // Défilable : clavier ouvert, la hauteur restante peut être
                  // inférieure à celle de l'état vide.
                  ? SingleChildScrollView(
                      child: EmptyState(
                        icon: AppIcons.search,
                        title: l10n.noCountryFound,
                        compact: true,
                      ),
                    )
                  : ListView.builder(
                      itemCount: _filteredCountries.length,
                      itemBuilder: (context, index) {
                        final item = _filteredCountries[index];
                        final val = widget.valueBuilder(item);
                        final name = item['name'] as String? ?? '';
                        final flag = item['flag'] as String? ?? '';
                        final isSelected = val == widget.initialValue;

                        return AppListRow(
                          leading: flag.isNotEmpty
                              ? Text(flag, style: theme.textTheme.titleLarge)
                              : null,
                          title: name,
                          // Le pays choisi est signalé par la coche.
                          trailing: isSelected
                              ? Icon(
                                  AppIcons.check,
                                  size: 20,
                                  color: theme.colorScheme.primary,
                                )
                              : null,
                          showChevron: false,
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                            vertical: AppSpacing.md,
                          ),
                          onTap: () {
                            widget.onSelected(val);
                            Navigator.pop(context);
                          },
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
