import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter_phone_direct_caller/flutter_phone_direct_caller.dart';
import 'package:permission_handler/permission_handler.dart';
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

class UssdService {
  static const _channel = MethodChannel('com.honowa.fimus/ussd');

  /// Exécution directe classique d'une chaîne USSD complète (ex: `*126#`).
  ///
  /// Mobile seulement : le module USSD n'est pas proposé sur web
  /// (`PlatformCapabilities.canDialUssd`), où cet appel échoue.
  static Future<void> executeUssd(
      String template, Map<String, String> values) async {
    final String finalCode = UssdFormatter.buildFinalCode(template, values);

    if (kIsWeb) throw const UssdException();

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
  }
}
