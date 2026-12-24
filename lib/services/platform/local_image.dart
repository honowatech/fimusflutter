/// Accès aux images stockées comme fichiers locaux (photos de produit prises
/// sur mobile).
///
/// Import conditionnel : `dart:io` n'existe pas sur web, où une photo ne peut
/// être qu'une URL (`photo_url` du serveur, `blob:` du sélecteur). Les écrans
/// passent par `ProductPhoto` (lib/widgets/product_photo.dart) et ne touchent
/// jamais `File` directement.
export 'local_image_stub.dart' if (dart.library.io) 'local_image_io.dart';
