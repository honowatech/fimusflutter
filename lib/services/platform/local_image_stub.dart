import 'package:flutter/painting.dart' show ImageProvider;

/// Web : pas de système de fichiers, aucun chemin local n'existe.
bool localFileExists(String path) => false;

/// Web : jamais d'image depuis un fichier local.
ImageProvider? localFileImage(String path) => null;
