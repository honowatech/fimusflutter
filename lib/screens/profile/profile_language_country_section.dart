import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:monitrack/l10n/app_localizations.dart';
import '../../providers/locale_provider.dart';
import '../../providers/product_provider.dart';
import '../../providers/profile_provider.dart';
import '../../utils/app_theme.dart';
import '../../utils/countries_data.dart';
import '../../utils/currency_converter.dart';
import '../../widgets/searchable_country_dropdown.dart';
import 'profile_preference_block.dart';
import '../../utils/formatters.dart';
import '../../widgets/app_icons.dart';

/// Bloc « Langue de l'application ».
class ProfileLanguageBlock extends StatelessWidget {
  const ProfileLanguageBlock({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Padding(
      padding: kProfileBlockPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ProfilePreferenceBlockHeader(icon: AppIcons.language, label: l10n.appLanguage),
          const SizedBox(height: AppSpacing.md),
          Consumer<LocaleProvider>(
            builder: (context, localeProvider, child) {
              return Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  ChoiceChip(
                    label: Text(l10n.french),
                    selected: localeProvider.locale.languageCode == 'fr',
                    onSelected: (selected) {
                      if (selected) {
                        localeProvider.setLocale(
                          const Locale('fr'),
                        );
                      }
                    },
                  ),
                  ChoiceChip(
                    label: Text(l10n.english),
                    selected: localeProvider.locale.languageCode == 'en',
                    onSelected: (selected) {
                      if (selected) {
                        localeProvider.setLocale(
                          const Locale('en'),
                        );
                      }
                    },
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Bloc « Pays » : la sélection met à jour le profil (et déclenche côté
/// [ProfileProvider] les traitements associés, dont la conversion des
/// montants).
class ProfileCountryBlock extends StatelessWidget {
  const ProfileCountryBlock({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Padding(
      padding: kProfileBlockPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ProfilePreferenceBlockHeader(icon: AppIcons.globe, label: l10n.country),
          const SizedBox(height: AppSpacing.md),
          Consumer<ProfileProvider>(
            builder: (context, profileProvider, child) {
              final currentCountry = profileProvider.profile.country;
              return SearchableCountryDropdown<String>(
                countries: CountriesData.countries,
                initialValue: currentCountry == 'Tous' ? null : currentCountry,
                labelBuilder: (c) => c['name'] ?? '',
                valueBuilder: (c) => c['name'] ?? '',
                decoration: InputDecoration(
                  // Bordure et rayon : ceux du thème des champs.
                  hintText: l10n.allCountries,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.md,
                  ),
                ),
                onChanged: (val) {
                  profileProvider.updateProfile(
                    profileProvider.profile.copyWith(
                      country: val ?? 'Tous',
                    ),
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Bloc « Devise ».
class ProfileCurrencyBlock extends StatelessWidget {
  const ProfileCurrencyBlock({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Padding(
      padding: kProfileBlockPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ProfilePreferenceBlockHeader(icon: AppIcons.money, label: l10n.currency),
          const SizedBox(height: AppSpacing.md),
          Consumer<ProfileProvider>(
            builder: (context, profileProvider, child) {
              final currentCurrency = profileProvider.profile.currency;
              final currencies = [
                'CFA',
                '€',
                '\$',
                '£',
                'XOF',
                'GNF',
                'CDF',
              ];
              return Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: currencies.map((c) {
                  return ChoiceChip(
                    label: Text(MoneyFormatter.display(c)),
                    // « CFA » (affiché FCFA ou XAF) et « XAF » désignent la même devise.
                    selected: CurrencyConverter.normalizeCode(currentCurrency) ==
                        CurrencyConverter.normalizeCode(c),
                    onSelected: (selected) async {
                      if (selected) {
                        await context
                            .read<ProductProvider>()
                            .freezeUnknownCurrency(currentCurrency);
                        profileProvider.updateProfile(
                          profileProvider.profile.copyWith(
                            currency: c,
                          ),
                        );
                      }
                    },
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }
}
