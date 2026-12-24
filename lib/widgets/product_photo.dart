import 'package:flutter/material.dart';

import '../services/platform/local_image.dart' as local_image;

/// Photo d'un produit, quelle que soit la forme de `photo_path`.
///
/// La colonne `photo_path` porte selon les cas un chemin de fichier local
/// (photo prise sur cet appareil), une URL `http(s)` (`photo_url` renvoyée par
/// le serveur, cf. `SyncService`) ou, sur web, une URL `blob:` / `data:` issue
/// du sélecteur. Un seul point de décision pour tous les écrans, sans `dart:io`.
class ProductPhoto extends StatelessWidget {
  const ProductPhoto({
    super.key,
    required this.path,
    required this.placeholder,
    this.fit = BoxFit.cover,
  });

  /// Valeur brute de `photo_path`, éventuellement nulle.
  final String? path;

  /// Affiché quand aucune image n'est exploitable.
  final Widget placeholder;

  final BoxFit fit;

  /// Vrai pour une URL que le moteur d'images sait charger directement.
  static bool isRemote(String path) {
    final scheme = Uri.tryParse(path)?.scheme.toLowerCase();
    return scheme == 'http' ||
        scheme == 'https' ||
        scheme == 'blob' ||
        scheme == 'data';
  }

  /// Fournisseur d'image pour [path], ou `null` si rien n'est affichable
  /// (chemin nul, fichier local absent, chemin local sur web).
  static ImageProvider? imageProvider(String? path) {
    if (path == null || path.trim().isEmpty) return null;
    if (isRemote(path)) return NetworkImage(path);
    return local_image.localFileImage(path);
  }

  /// Vrai si [path] donnera une image (raccourci pour les mises en page qui
  /// réservent la place avant de construire l'image).
  static bool hasImage(String? path) => imageProvider(path) != null;

  @override
  Widget build(BuildContext context) {
    final provider = imageProvider(path);
    if (provider == null) return placeholder;
    return Image(
      image: provider,
      fit: fit,
      // Fichier supprimé entre-temps, URL expirée (`blob:` après rechargement)
      // ou réseau absent : on retombe sur le pictogramme plutôt que sur
      // l'icône d'erreur de Flutter.
      errorBuilder: (_, __, ___) => placeholder,
    );
  }
}
