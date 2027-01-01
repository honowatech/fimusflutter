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
  static const IconData removeMember = Icons.person_remove_alt_1_outlined;
  static const IconData phone = Icons.phone_outlined;

  // Navigation (phase 4)
  static const IconData teamSelected = Icons.groups_rounded;
  static const IconData notificationsSelected = Icons.notifications_rounded;
  static const IconData pointOfSale = Icons.point_of_sale_outlined;
  static const IconData pointOfSaleSelected = Icons.point_of_sale_rounded;
  static const IconData forward = Icons.arrow_forward_rounded;
  static const IconData arrowUp = Icons.arrow_upward_rounded;
  static const IconData arrowDown = Icons.arrow_downward_rounded;

  // Actions (phase 4)
  static const IconData deleteForever = Icons.delete_forever_outlined;
  static const IconData deleteAll = Icons.delete_sweep_outlined;
  static const IconData save = Icons.save_outlined;
  static const IconData refresh = Icons.refresh_rounded;
  static const IconData reset = Icons.restart_alt_rounded;
  static const IconData download = Icons.download_rounded;
  static const IconData upload = Icons.upload_rounded;
  static const IconData cloudUpload = Icons.cloud_upload_outlined;
  static const IconData sort = Icons.sort_rounded;
  static const IconData swap = Icons.swap_horiz_rounded;
  static const IconData swapVertical = Icons.swap_vert_rounded;
  static const IconData filterOff = Icons.filter_alt_off_outlined;
  static const IconData checkAll = Icons.done_all_rounded;
  static const IconData cancel = Icons.cancel_outlined;
  static const IconData backspace = Icons.backspace_outlined;
  static const IconData login = Icons.login_rounded;
  static const IconData qrScan = Icons.qr_code_scanner_rounded;
  static const IconData camera = Icons.camera_alt_outlined;
  static const IconData gallery = Icons.photo_library_outlined;
  static const IconData addPhoto = Icons.add_a_photo_outlined;
  static const IconData visible = Icons.visibility_outlined;
  static const IconData hidden = Icons.visibility_off_outlined;
  static const IconData switchAccount = Icons.switch_account_outlined;

  // États (phase 4)
  static const IconData successFilled = Icons.check_circle_rounded;
  static const IconData cloudDone = Icons.cloud_done_outlined;
  static const IconData help = Icons.help_outline_rounded;
  static const IconData verified = Icons.verified_outlined;
  static const IconData verifiedUser = Icons.verified_user_outlined;
  static const IconData experimental = Icons.science_outlined;
  static const IconData update = Icons.system_update_rounded;
  static const IconData network = Icons.network_check_rounded;
  static const IconData batteryAlert = Icons.battery_alert_rounded;
  static const IconData star = Icons.star_rounded;

  // Temps et rappels (phase 4)
  static const IconData schedule = Icons.schedule_rounded;
  static const IconData history = Icons.history_rounded;
  static const IconData event = Icons.event_outlined;
  static const IconData eventBusy = Icons.event_busy_outlined;
  static const IconData eventAvailable = Icons.event_available_outlined;
  static const IconData calendarEdit = Icons.edit_calendar_outlined;
  static const IconData recurring = Icons.event_repeat_outlined;
  static const IconData repeat = Icons.repeat_rounded;
  static const IconData timer = Icons.timer_outlined;
  static const IconData timerOff = Icons.timer_off_outlined;
  static const IconData alarm = Icons.alarm_rounded;
  static const IconData alarmOn = Icons.alarm_on_rounded;
  static const IconData alarmOff = Icons.alarm_off_rounded;
  static const IconData alarmAdd = Icons.alarm_add_rounded;
  static const IconData notificationsActive = Icons.notifications_active_outlined;
  static const IconData notificationsOff = Icons.notifications_off_outlined;
  static const IconData quietHours = Icons.bedtime_outlined;
  static const IconData announcement = Icons.campaign_outlined;

  // Argent (phase 4)
  static const IconData payments = Icons.payments_outlined;
  static const IconData money = Icons.attach_money_rounded;
  static const IconData moneyOff = Icons.money_off_rounded;
  static const IconData currencyExchange = Icons.currency_exchange_rounded;
  static const IconData percent = Icons.percent_rounded;
  static const IconData calculator = Icons.calculate_outlined;
  static const IconData receipt = Icons.receipt_long_outlined;
  static const IconData categories = Icons.category_outlined;
  static const IconData label = Icons.label_outline_rounded;
  static const IconData note = Icons.sticky_note_2_outlined;
  static const IconData handshake = Icons.handshake_outlined;
  static const IconData shoppingBag = Icons.shopping_bag_outlined;
  static const IconData inventory = Icons.inventory_2_outlined;
  static const IconData list = Icons.list_alt_rounded;
  static const IconData lineChart = Icons.show_chart_rounded;
  static const IconData barChart = Icons.bar_chart_rounded;
  static const IconData pieChart = Icons.pie_chart_outline_rounded;
  static const IconData insights = Icons.insights_rounded;
  static const IconData analytics = Icons.analytics_outlined;

  // Personnes et identité (phase 4)
  static const IconData people = Icons.people_outline_rounded;
  static const IconData peopleSelected = Icons.people_alt_rounded;
  static const IconData avatar = Icons.account_circle_outlined;
  static const IconData badge = Icons.badge_outlined;
  static const IconData business = Icons.business_outlined;
  static const IconData contactPhone = Icons.contact_phone_outlined;
  static const IconData email = Icons.email_outlined;
  static const IconData emailRead = Icons.mark_email_read_outlined;
  static const IconData at = Icons.alternate_email_rounded;
  static const IconData flag = Icons.flag_outlined;
  static const IconData language = Icons.language_rounded;
  static const IconData globe = Icons.public_rounded;

  // Téléphone et opérateurs (phase 4)
  static const IconData sim = Icons.sim_card_outlined;
  static const IconData device = Icons.phone_android_rounded;
  static const IconData operator = Icons.cell_tower_rounded;

  // Sécurité et apparence (phase 4)
  static const IconData lockReset = Icons.lock_reset_rounded;
  static const IconData key = Icons.vpn_key_outlined;
  static const IconData pin = Icons.pin_outlined;
  static const IconData fingerprint = Icons.fingerprint_rounded;
  static const IconData security = Icons.security_rounded;
  static const IconData lightMode = Icons.light_mode_outlined;
  static const IconData darkMode = Icons.dark_mode_outlined;
  static const IconData autoMode = Icons.brightness_auto_outlined;
  static const IconData appearance = Icons.brightness_6_outlined;
  static const IconData palette = Icons.palette_outlined;
}
