import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:monitrack/providers/profile_provider.dart';
import 'package:monitrack/services/auth_service.dart';
import 'package:monitrack/utils/api_client.dart';
import 'package:monitrack/utils/api_config.dart';

import 'sync_fake_dio.dart';

/// Le changement de profil, permis une seule fois, n'était jamais envoyé :
/// l'ancien profil revenait au redémarrage, changement consommé.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const utilisateur = {
    'id': 1,
    'pseudo': 'awa',
    'country_id': 37,
    'type': 'kiosque',
  };

  setUp(() {
    SharedPreferences.setMockInitialValues({
      ApiConfig.env.scoped('auth_active_user_id'): '1',
      ApiConfig.env.scoped('auth_sessions'): jsonEncode([utilisateur]),
    });
    FlutterSecureStorage.setMockInitialValues({
      '${ApiConfig.env.scoped('auth_token')}_1': 'jeton-de-test',
    });
  });

  tearDown(ApiClient.debugReset);

  test('le nouveau profil est envoyé au serveur et gardé en cache', () async {
    Object? envoye;
    ApiClient.debugOverride(dioFeint((options) {
      if (options.path.endsWith('/complete-profile')) {
        envoye = options.data;
        return reponseJson(options, {
          'user': {...utilisateur, 'type': 'petit_commerce'},
        });
      }
      return reponseJson(options, utilisateur);
    }));

    final profil = ProfileProvider();
    expect(await profil.changeProfileType('petit_commerce'), isTrue);
    expect(envoye,
        {'pseudo': 'awa', 'country_id': 37, 'type': 'petit_commerce'});
    expect(profil.profile.type, 'petit_commerce');
    expect(profil.profile.hasChangedType, isTrue);
    expect((await AuthService().getCachedUser())?['type'], 'petit_commerce');
  });

  test('sans réseau, rien ne change et l’essai n’est pas consommé', () async {
    ApiClient.debugOverride(dioFeint((options) => throw panneReseau(options)));

    final profil = ProfileProvider();
    final avant = profil.profile.type;
    expect(await profil.changeProfileType('petit_commerce'), isFalse);
    expect(profil.profile.type, avant);
    expect(profil.profile.hasChangedType, isFalse);
  });
}
