import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../utils/app_theme.dart';

/// Anneau de focus pour la navigation au clavier (web).
///
/// Material ne signale le focus que par un léger voile sur le composant, peu
/// lisible sur un bouton plein. Ce widget, posé une seule fois au-dessus du
/// navigateur, dessine un anneau autour de l'élément qui a le focus dès que
/// l'utilisateur se sert du clavier (Tab, flèches) ; un clic ou un appui le
/// fait disparaître. Tous les écrans en héritent sans y toucher.
///
/// Les champs de saisie sont ignorés : leur bordure change déjà de couleur.
class KeyboardFocusRing extends StatefulWidget {
  const KeyboardFocusRing({
    super.key,
    required this.child,
    this.enabled = kIsWeb,
  });

  final Widget child;

  /// Actif sur le web seulement par défaut : sur mobile, le comportement
  /// reste celui d'avant.
  final bool enabled;

  /// Clé du calque où l'anneau est dessiné (tests).
  @visibleForTesting
  static const Key ringKey = ValueKey<String>('keyboard-focus-ring');

  @override
  State<KeyboardFocusRing> createState() => _KeyboardFocusRingState();
}

class _KeyboardFocusRingState extends State<KeyboardFocusRing>
    with WidgetsBindingObserver {
  final ValueNotifier<Rect?> _rect = ValueNotifier<Rect?>(null);
  Timer? _settleTimer;
  bool _measureScheduled = false;

  @override
  void initState() {
    super.initState();
    if (!widget.enabled) return;
    FocusManager.instance.addListener(_onFocusChanged);
    FocusManager.instance.addHighlightModeListener(_onHighlightMode);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    if (widget.enabled) {
      FocusManager.instance.removeListener(_onFocusChanged);
      FocusManager.instance.removeHighlightModeListener(_onHighlightMode);
      WidgetsBinding.instance.removeObserver(this);
    }
    _settleTimer?.cancel();
    _rect.dispose();
    super.dispose();
  }

  @override
  void didChangeMetrics() => _scheduleMeasure();

  void _onHighlightMode(FocusHighlightMode mode) => _onFocusChanged();

  void _onFocusChanged() {
    _scheduleMeasure();
    // L'élément peut encore bouger après le changement de focus (transition
    // de page, ouverture d'une feuille) : seconde mesure une fois posé.
    _settleTimer?.cancel();
    if (_target() != null) {
      _settleTimer = Timer(const Duration(milliseconds: 350), _scheduleMeasure);
    }
  }

  void _scheduleMeasure() {
    if (_measureScheduled || !mounted) return;
    _measureScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _measureScheduled = false;
      if (mounted) _measure();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  /// Élément à entourer, ou `null` (souris/tactile, champ de saisie, portée de
  /// focus, nœud technique hors de l'ordre de tabulation).
  FocusNode? _target() {
    final manager = FocusManager.instance;
    if (manager.highlightMode != FocusHighlightMode.traditional) return null;
    final node = manager.primaryFocus;
    if (node == null || node is FocusScopeNode || node.skipTraversal) {
      return null;
    }
    final nodeContext = node.context;
    if (nodeContext == null || !nodeContext.mounted) return null;
    if (nodeContext.findAncestorWidgetOfExactType<EditableText>() != null) {
      return null;
    }
    return node;
  }

  void _measure() {
    final node = _target();
    final box = context.findRenderObject();
    if (node == null || box is! RenderBox || !box.hasSize) {
      _rect.value = null;
      return;
    }
    final target = node.context?.findRenderObject();
    if (target is! RenderBox || !target.attached || !target.hasSize) {
      _rect.value = null;
      return;
    }
    final global = node.rect;
    final local = box.globalToLocal(global.topLeft) & global.size;
    // Un nœud qui couvre la page entière n'est pas un contrôle.
    final coversPage = local.width >= box.size.width * 0.95 &&
        local.height >= box.size.height * 0.6;
    _rect.value = local.isEmpty || coversPage ? null : local;
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    final color = Theme.of(context).colorScheme.primary;
    return NotificationListener<ScrollNotification>(
      onNotification: (_) {
        if (_rect.value != null) _scheduleMeasure();
        return false;
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          widget.child,
          Positioned.fill(
            child: IgnorePointer(
              child: ValueListenableBuilder<Rect?>(
                valueListenable: _rect,
                builder: (context, rect, _) => CustomPaint(
                  key: KeyboardFocusRing.ringKey,
                  painter: rect == null
                      ? null
                      : FocusRingPainter(rect: rect, color: color),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Dessin de l'anneau ; public pour que les tests lisent [rect].
@visibleForTesting
class FocusRingPainter extends CustomPainter {
  const FocusRingPainter({required this.rect, required this.color});

  final Rect rect;
  final Color color;

  static const double _gap = 2;
  static const double _width = 2;

  @override
  void paint(Canvas canvas, Size size) {
    final ring = rect.inflate(_gap + _width / 2);
    // Contrôle à peu près carré et petit (bouton à icône) : anneau rond.
    final compact =
        rect.longestSide <= 64 && rect.longestSide / rect.shortestSide < 1.25;
    final radius = compact
        ? ring.shortestSide / 2
        : (AppRadius.md + _gap).clamp(0.0, ring.shortestSide / 2);
    canvas.drawRRect(
      RRect.fromRectAndRadius(ring, Radius.circular(radius)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = _width
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(FocusRingPainter oldDelegate) =>
      oldDelegate.rect != rect || oldDelegate.color != color;
}
