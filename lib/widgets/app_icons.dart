import 'package:flutter/material.dart';

/// Icônes de l'application, nommées par leur rôle.
///
/// Les écrans doivent passer par cette classe plutôt que par `Icons.*` : le
/// jour où le jeu d'icônes change (jeu au trait type Lucide ou Phosphor), seul
/// ce fichier est à modifier. En attendant ce choix, chaque rôle pointe sur la
/// variante Material arrondie ou au trait la plus sobre.
class AppIcons {
  const AppIcons._();

  // Navigation
  static const IconData home = Icons.home_outlined;
  static const IconData homeSelected = Icons.home_rounded;
  static const IconData expenses = Icons.account_balance_wallet_outlined;
  static const IconData expensesSelected = Icons.account_balance_wallet_rounded;
  static const IconData debts = Icons.compare_arrows_rounded;
  static const IconData ussd = Icons.dialpad_rounded;
  static const IconData products = Icons.storefront_outlined;
  static const IconData productsSelected = Icons.storefront_rounded;
  static const IconData team = Icons.groups_outlined;
  static const IconData profile = Icons.person_outline_rounded;
  static const IconData profileSelected = Icons.person_rounded;
  static const IconData notifications = Icons.notifications_none_rounded;
  static const IconData back = Icons.arrow_back_rounded;
  static const IconData chevron = Icons.chevron_right_rounded;
  static const IconData close = Icons.close_rounded;
  static const IconData expand = Icons.expand_more_rounded;

  // Actions
  static const IconData add = Icons.add_rounded;
  static const IconData edit = Icons.edit_outlined;
  static const IconData delete = Icons.delete_outline_rounded;
  static const IconData search = Icons.search_rounded;
  static const IconData filter = Icons.tune_rounded;
  static const IconData share = Icons.ios_share_rounded;
  static const IconData copy = Icons.copy_rounded;
  static const IconData sync = Icons.sync_rounded;
  static const IconData more = Icons.more_vert_rounded;
  static const IconData check = Icons.check_rounded;
  static const IconData calendar = Icons.calendar_today_outlined;
  static const IconData logout = Icons.logout_rounded;
  static const IconData settings = Icons.settings_outlined;
  static const IconData lock = Icons.lock_outline_rounded;

  // États
  static const IconData success = Icons.check_circle_outline_rounded;
  static const IconData error = Icons.error_outline_rounded;
  static const IconData warning = Icons.warning_amber_rounded;
  static const IconData info = Icons.info_outline_rounded;
  static const IconData offline = Icons.cloud_off_outlined;
  static const IconData empty = Icons.inbox_outlined;

  // Argent
  static const IconData income = Icons.south_west_rounded;
  static const IconData expense = Icons.north_east_rounded;
  static const IconData account = Icons.account_balance_outlined;
  static const IconData category = Icons.sell_outlined;
  static const IconData contact = Icons.person_add_alt_outlined;
  static const IconData phone = Icons.phone_outlined;
}
