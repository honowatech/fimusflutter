import 'package:flutter/material.dart';
import 'package:monitrack/l10n/app_localizations.dart';

import '../models/account_type.dart';
import '../widgets/app_icons.dart';

/// Présentation d'un [AccountType] : libellé traduit, sous-titre et icône.
///
/// `AccountType.label` reste en français (il n'a pas accès aux traductions) :
/// les écrans passent par ici pour suivre la langue de l'application.
extension AccountTypeUi on AccountType {
  String localizedLabel(AppLocalizations l10n) => switch (this) {
        AccountType.particulier => l10n.profileTypePersonal,
        AccountType.petitCommerce => l10n.profileTypeSmallBusiness,
        AccountType.entreprise => l10n.profileTypeCompany,
        AccountType.kiosque => l10n.profileTypeKiosk,
      };

  String localizedDescription(AppLocalizations l10n) => switch (this) {
        AccountType.particulier => l10n.personalManagement,
        AccountType.petitCommerce => l10n.profileTypeSmallBusinessDesc,
        AccountType.entreprise => l10n.profileTypeCompanyDesc,
        AccountType.kiosque => l10n.profileTypeKioskDesc,
      };

  IconData get icon => switch (this) {
        AccountType.particulier => AppIcons.profileSelected,
        AccountType.petitCommerce => AppIcons.productsSelected,
        AccountType.entreprise => AppIcons.business,
        AccountType.kiosque => AppIcons.pointOfSaleSelected,
      };
}
