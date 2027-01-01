import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

/// Ce que la plateforme d'exécution sait faire.
///
/// Source de vérité unique pour les écrans et services qui doivent se replier
/// sur web (docs/plan-compatibilite-web.md §3) : un navigateur ne compose pas
/// de code USSD, n'ouvre pas le carnet d'adresses, n'a ni biométrie, ni
/// notifications locales, ni pushs Firebase (hors périmètre v1), ni système de
/// fichiers pour les photos.
///
/// Objet injecté par Provider plutôt que tests directs de `kIsWeb` dans les
/// widgets : `kIsWeb` ne se bascule pas sous `flutter test`, alors qu'une
/// instance [web] se fournit en une ligne à un arbre de test.
@immutable
class PlatformCapabilities {
  const PlatformCapabilities({
    required this.canDialUssd,
    required this.canPickContact,
    required this.canUseBiometrics,
    required this.canScheduleLocalReminders,
    required this.canReceivePush,
    required this.supportsInAppUpdate,
    required this.canPickLocalPhotos,
  });

  /// Composition directe d'un code USSD (`*126#`) par le téléphone. Sans elle,
  /// tout le module USSD est absent : onglet, raccourci, opérateurs, historique.
  final bool canDialUssd;

  /// Sélecteur de contacts natif.
  final bool canPickContact;

  /// Empreinte / visage via `local_auth`.
  final bool canUseBiometrics;

  /// Rappels planifiés localement (`flutter_local_notifications`).
  final bool canScheduleLocalReminders;

  /// Réception de pushs Firebase.
  final bool canReceivePush;

  /// Mise à jour in-app Google Play.
  final bool supportsInAppUpdate;

  /// Photo de produit prise ou choisie puis conservée comme fichier local.
  final bool canPickLocalPhotos;

  /// Mobile (Android, iOS) : tout est disponible.
  static const native = PlatformCapabilities(
    canDialUssd: true,
    canPickContact: true,
    canUseBiometrics: true,
    canScheduleLocalReminders: true,
    canReceivePush: true,
    supportsInAppUpdate: true,
    canPickLocalPhotos: true,
  );

  /// Navigateur : consultation et saisie, sans USSD, synchronisées avec la même API.
  static const web = PlatformCapabilities(
    canDialUssd: false,
    canPickContact: false,
    canUseBiometrics: false,
    canScheduleLocalReminders: false,
    canReceivePush: false,
    supportsInAppUpdate: false,
    canPickLocalPhotos: false,
  );

  /// Capacités de la plateforme qui exécute réellement l'application.
  static PlatformCapabilities get current => kIsWeb ? web : native;

  /// Instance fournie par Provider, sinon [current] (arbres de test ou
  /// widgets montés hors de l'application).
  static PlatformCapabilities of(BuildContext context) {
    try {
      return Provider.of<PlatformCapabilities>(context, listen: false);
    } on ProviderNotFoundException {
      return current;
    }
  }

  /// Vrai si l'une au moins des notifications (locales ou push) est possible :
  /// pilote l'écran de réglages des notifications.
  bool get supportsNotifications => canScheduleLocalReminders || canReceivePush;
}
