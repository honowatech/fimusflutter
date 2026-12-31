import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monitrack/config/platform_capabilities.dart';
import 'package:monitrack/widgets/product_photo.dart';
import 'package:provider/provider.dart';

void main() {
  group('PlatformCapabilities', () {
    test('le web est un mode consultation : rien de natif', () {
      const web = PlatformCapabilities.web;
      expect(web.canDialUssd, isFalse);
      expect(web.canPickContact, isFalse);
      expect(web.canUseBiometrics, isFalse);
      expect(web.canScheduleLocalReminders, isFalse);
      expect(web.canReceivePush, isFalse);
      expect(web.supportsInAppUpdate, isFalse);
      expect(web.canPickLocalPhotos, isFalse);
      expect(web.supportsNotifications, isFalse);
    });

    test('le mobile a tout, et les tests tournent en mobile', () {
      const native = PlatformCapabilities.native;
      expect(native.canDialUssd, isTrue);
      expect(native.supportsNotifications, isTrue);
      expect(PlatformCapabilities.current, same(native));
    });

    testWidgets('of() lit le Provider, sinon la plateforme courante',
        (tester) async {
      PlatformCapabilities? provided;
      PlatformCapabilities? fallback;
      await tester.pumpWidget(
        Provider<PlatformCapabilities>.value(
          value: PlatformCapabilities.web,
          child: Builder(builder: (context) {
            provided = PlatformCapabilities.of(context);
            return const SizedBox.shrink();
          }),
        ),
      );
      await tester.pumpWidget(Builder(builder: (context) {
        fallback = PlatformCapabilities.of(context);
        return const SizedBox.shrink();
      }));
      expect(provided, same(PlatformCapabilities.web));
      expect(fallback, same(PlatformCapabilities.current));
    });
  });

  group('ProductPhoto.imageProvider', () {
    test('URL distante ou blob : image réseau', () {
      expect(ProductPhoto.imageProvider('https://fimus.honowa.com/storage/p.jpg'),
          isA<NetworkImage>());
      expect(ProductPhoto.imageProvider('blob:http://localhost:5000/abc'),
          isA<NetworkImage>());
      expect(ProductPhoto.isRemote('data:image/png;base64,AAAA'), isTrue);
    });

    test('chemin nul, vide ou fichier absent : rien à afficher', () {
      expect(ProductPhoto.imageProvider(null), isNull);
      expect(ProductPhoto.imageProvider('   '), isNull);
      expect(ProductPhoto.imageProvider('/data/user/0/absent/photo.jpg'), isNull);
      expect(ProductPhoto.hasImage('C:/nulle/part.png'), isFalse);
    });
  });
}
