/// Copie de la base partagée historique (pré-multicompte) vers la base d'un
/// compte, lorsque celle-ci n'existe pas encore.
///
/// Import conditionnel : `dart:io` n'existe pas sur web, et un `import`
/// inconditionnel y était seulement *toléré* par le compilateur (toute
/// exécution aurait levé). Cette façade choisit l'implémentation à la
/// compilation : fichiers réels sur mobile/desktop, non-opération sur web
/// (docs/plan-compatibilite-web.md §2, docs/reste-a-faire.md §5.2).
export 'legacy_db_copy_stub.dart'
    if (dart.library.io) 'legacy_db_copy_io.dart';
