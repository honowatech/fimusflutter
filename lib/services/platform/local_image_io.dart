import 'dart:io';

import 'package:flutter/painting.dart' show FileImage, ImageProvider;

/// Vrai si [path] désigne un fichier présent sur l'appareil.
bool localFileExists(String path) {
  try {
    return File(path).existsSync();
  } catch (_) {
    return false;
  }
}

/// Fournisseur d'image pour un fichier local, ou `null` s'il n'existe pas.
ImageProvider? localFileImage(String path) =>
    localFileExists(path) ? FileImage(File(path)) : null;
