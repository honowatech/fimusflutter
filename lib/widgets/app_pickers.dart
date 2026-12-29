import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../utils/app_theme.dart';
import 'app_icons.dart';

/// Choix d'une date dans une feuille du bas (remplace `showDatePicker`).
///
/// Même contrat que `showDatePicker` : renvoie la date choisie, ou `null` si
/// la feuille est fermée sans valider. [initialDate] est ramenée dans
/// l'intervalle [firstDate]–[lastDate] si elle en sort.
Future<DateTime?> showAppDatePicker(
  BuildContext context, {
  required DateTime initialDate,
  required DateTime firstDate,
  required DateTime lastDate,
  String? title,
}) {
  var selected = initialDate.isBefore(firstDate)
      ? firstDate
      : (initialDate.isAfter(lastDate) ? lastDate : initialDate);

  return showModalBottomSheet<DateTime>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) {
      final theme = Theme.of(ctx);
      final l10n = AppLocalizations.of(ctx);
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            0,
            AppSpacing.lg,
            AppSpacing.lg,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (title != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: Text(
                    title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              CalendarDatePicker(
                initialDate: selected,
                firstDate: firstDate,
                lastDate: lastDate,
                onDateChanged: (date) => selected = date,
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: Text(l10n?.cancel ?? 'Cancel'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => Navigator.pop(ctx, selected),
                      child: Text(l10n?.validate ?? 'OK'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// Une option de [showAppSelect].
class AppSelectOption<T> {
  final T value;
  final String label;
  final String? subtitle;
  final IconData? icon;

  const AppSelectOption({
    required this.value,
    required this.label,
    this.subtitle,
    this.icon,
  });
}

/// Choix d'une valeur dans une liste, en feuille du bas (remplace les listes
/// déroulantes Material). Renvoie la valeur choisie, ou `null` si la feuille
/// est fermée sans choix.
///
/// Si une option porte elle-même la valeur `null` (« Aucun compte »), utiliser
/// [showAppSelectOption], qui distingue ce choix d'une fermeture.
Future<T?> showAppSelect<T>(
  BuildContext context, {
  required String title,
  required List<AppSelectOption<T>> options,
  T? selected,
}) async {
  final option = await showAppSelectOption<T>(
    context,
    title: title,
    options: options,
    selected: selected,
  );
  return option?.value;
}

/// Comme [showAppSelect], mais renvoie l'option choisie plutôt que sa valeur :
/// `null` signifie alors toujours « feuille fermée sans choix ».
Future<AppSelectOption<T>?> showAppSelectOption<T>(
  BuildContext context, {
  required String title,
  required List<AppSelectOption<T>> options,
  T? selected,
}) {
  return showModalBottomSheet<AppSelectOption<T>>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) {
      final theme = Theme.of(ctx);
      final scheme = theme.colorScheme;
      return SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(ctx).height * 0.7,
          ),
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
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: options.length,
                  itemBuilder: (_, index) {
                    final option = options[index];
                    final isSelected = option.value == selected;
                    return InkWell(
                      onTap: () => Navigator.pop(ctx, option),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.lg,
                          vertical: AppSpacing.md,
                        ),
                        child: Row(
                          children: [
                            if (option.icon != null) ...[
                              Icon(
                                option.icon,
                                size: 20,
                                color: isSelected
                                    ? scheme.primary
                                    : scheme.onSurfaceVariant,
                              ),
                              const SizedBox(width: AppSpacing.md),
                            ],
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    option.label,
                                    style: theme.textTheme.bodyLarge?.copyWith(
                                      fontWeight: isSelected
                                          ? FontWeight.w600
                                          : FontWeight.w400,
                                      color: isSelected
                                          ? scheme.primary
                                          : scheme.onSurface,
                                    ),
                                  ),
                                  if (option.subtitle != null)
                                    Text(
                                      option.subtitle!,
                                      style:
                                          theme.textTheme.bodySmall?.copyWith(
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            if (isSelected)
                              Icon(
                                AppIcons.check,
                                size: 20,
                                color: scheme.primary,
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
          ),
        ),
      );
    },
  );
}

/// Champ de formulaire qui ouvre [showAppSelect] (remplace
/// `DropdownButtonFormField`).
///
/// Se présente comme un champ de saisie du thème. [value] doit correspondre à
/// une option ; une valeur absente de [options] est affichée comme « rien de
/// choisi » au lieu de lever une erreur. Une option peut porter la valeur
/// `null` (« Aucun »).
class AppSelectField<T> extends FormField<T> {
  final List<AppSelectOption<T>> options;
  final ValueChanged<T?>? onChanged;

  AppSelectField({
    super.key,
    required this.options,
    required T? value,
    required this.onChanged,
    InputDecoration decoration = const InputDecoration(),
    String? sheetTitle,
    super.validator,
    super.autovalidateMode,
    bool enabled = true,
  }) : super(
          initialValue: value,
          enabled: enabled,
          builder: (state) {
            final field = state as _AppSelectFieldState<T>;
            final context = field.context;
            final theme = Theme.of(context);
            final scheme = theme.colorScheme;
            AppSelectOption<T>? current;
            for (final option in options) {
              if (option.value == field.value) {
                current = option;
                break;
              }
            }
            final active = enabled && onChanged != null;
            final title = sheetTitle ??
                decoration.labelText ??
                decoration.hintText ??
                '';

            Future<void> open() async {
              final picked = await showAppSelectOption<T>(
                context,
                title: title,
                options: options,
                selected: field.value,
              );
              if (picked == null) return;
              field.didChange(picked.value);
              onChanged?.call(picked.value);
            }

            return Semantics(
              button: true,
              enabled: active,
              child: InkWell(
                onTap: active ? open : null,
                borderRadius: BorderRadius.circular(AppRadius.md),
                child: InputDecorator(
                  decoration: decoration.copyWith(
                    errorText: field.errorText,
                    enabled: active,
                    suffixIcon: Icon(
                      AppIcons.expand,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  isEmpty: current == null,
                  child: current == null
                      ? null
                      : Text(
                          current.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyLarge?.copyWith(
                            color: active
                                ? scheme.onSurface
                                : scheme.onSurfaceVariant,
                          ),
                        ),
                ),
              ),
            );
          },
        );

  @override
  FormFieldState<T> createState() => _AppSelectFieldState<T>();
}

class _AppSelectFieldState<T> extends FormFieldState<T> {
  @override
  void didUpdateWidget(covariant AppSelectField<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Le parent reste maître de la valeur (comme `DropdownButtonFormField`).
    if (oldWidget.initialValue != widget.initialValue) {
      setValue(widget.initialValue);
    }
  }
}

/// Sélecteur compact pour les barres de filtres (remplace un `DropdownButton`
/// sans soulignement) : libellé de l'option courante et chevron, ouvrant
/// [showAppSelect].
class AppSelectPill<T> extends StatelessWidget {
  final T value;
  final List<AppSelectOption<T>> options;
  final ValueChanged<T> onChanged;

  /// Titre de la feuille de choix.
  final String title;

  const AppSelectPill({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
    required this.title,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    var label = '';
    for (final option in options) {
      if (option.value == value) {
        label = option.label;
        break;
      }
    }
    return Semantics(
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.sm),
        onTap: () async {
          final picked = await showAppSelectOption<T>(
            context,
            title: title,
            options: options,
            selected: value,
          );
          if (picked != null) onChanged(picked.value);
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.sm,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Icon(AppIcons.expand, size: 18, color: scheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}
