import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter_phone_direct_caller/flutter_phone_direct_caller.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:url_launcher/url_launcher.dart';
import '../utils/ussd_formatter.dart';
import '../l10n/app_localizations.dart';

/// Le code n'a pas pu être lancé. L'écran en tire un message traduit, au lieu
/// du texte technique « Exception: … » affiché auparavant.
class UssdException implements Exception {
  const UssdException({this.permissionDenied = false});

  final bool permissionDenied;

  static String message(AppLocalizations l10n, Object error) =>
      error is UssdException && error.permissionDenied
          ? l10n.ussdPermissionDenied
          : l10n.ussdLaunchFailed;
}

/// Ce qu'il est advenu d'une demande d'exécution USSD.
enum UssdExecution {
  /// Le téléphone a composé le code (Android via le canal natif, iOS via
  /// le composeur).
  dialed,

  /// Mode consultation (web) : le code a été copié dans le presse-papiers et
  /// le composeur ouvert si l'appareil en a un. L'appelant doit le dire à
  /// l'utilisateur, qui compose lui-même.
  copiedForManualDial,
}

class UssdService {
  static const _channel = MethodChannel('com.honowa.fimus/ussd');

  /// Exécution directe classique d'une chaîne USSD complète (ex: `*126#`).
  ///
  /// Sur web, un navigateur ne compose pas de code USSD : le code est copié
  /// et un lien `tel:` est tenté (il pré-remplit le composeur sur un
  /// téléphone, ne fait rien sur un ordinateur). Voir
  /// docs/plan-compatibilite-web.md §3.1.
  static Future<UssdExecution> executeUssd(
      String template, Map<String, String> values) async {
    final String finalCode = UssdFormatter.buildFinalCode(template, values);

    if (kIsWeb) {
      await copyForManualDial(finalCode);
      return UssdExecution.copiedForManualDial;
    }

    // Demander la permission d'appel si ce n'est pas déjà fait
    var status = await Permission.phone.status;
    if (!status.isGranted) {
      status = await Permission.phone.request();
      if (!status.isGranted) {
        throw const UssdException(permissionDenied: true);
      }
    }

    if (defaultTargetPlatform == TargetPlatform.android) {
      try {
        final bool? success = await _channel.invokeMethod<bool>('callUssd', {'code': finalCode});
        if (success != true) {
          throw Exception('Impossible de lancer le code USSD');
        }
      } on PlatformException catch (e) {
        throw Exception('Erreur lors de l\'exécution USSD: ${e.message}');
      }
    } else {
      bool? res = await FlutterPhoneDirectCaller.callNumber(finalCode);
      if (res != true) {
        throw Exception('Impossible de lancer le code USSD: $finalCode');
      }
    }
    return UssdExecution.dialed;
  }

  /// Mode consultation : copie [code] dans le presse-papiers puis tente
  /// d'ouvrir le composeur. Le `#` est encodé (`tel:*126%23`), sans quoi le
  /// navigateur le lirait comme un fragment d'URL.
  static Future<void> copyForManualDial(String code) async {
    await Clipboard.setData(ClipboardData(text: code));
    try {
      final uri = Uri(scheme: 'tel', path: code);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri);
      }
    } catch (_) {
      // Pas de composeur (ordinateur) : la copie suffit.
    }
  }
}
