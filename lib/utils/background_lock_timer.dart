import 'package:flutter/widgets.dart' show AppLifecycleState;

/// Décide, au retour dans l'app, si elle est restée assez longtemps en
/// arrière-plan pour redemander le code PIN.
///
/// Flutter repasse par `inactive` en revenant (paused → hidden → inactive →
/// resumed). L'ancien code notait l'heure à chaque `inactive`, donc aussi
/// juste avant `resumed` : la durée mesurée valait toujours zéro et le verrou
/// ne se déclenchait jamais. Seul le premier état quitté compte.
class BackgroundLockTimer {
  BackgroundLockTimer({this.delay = const Duration(seconds: 15)});

  final Duration delay;
  DateTime? _leftAt;

  /// À appeler à chaque changement d'état. Vrai s'il faut verrouiller.
  ///
  /// [unlocked] : rien à mesurer quand l'app est déjà verrouillée. L'invite
  /// d'empreinte fait elle aussi passer par `inactive`, et y rester plus de
  /// [delay] reverrouillerait l'app juste après une empreinte reconnue.
  bool shouldLock(
    AppLifecycleState state, {
    required bool unlocked,
    DateTime? now,
  }) {
    final instant = now ?? DateTime.now();
    if (state != AppLifecycleState.resumed) {
      if (unlocked) _leftAt ??= instant;
      return false;
    }
    final leftAt = _leftAt;
    _leftAt = null;
    return leftAt != null && instant.difference(leftAt) >= delay;
  }
}
