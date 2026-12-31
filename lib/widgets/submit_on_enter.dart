import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Valide un formulaire quand l'utilisateur appuie sur Entrée dans un champ
/// d'une seule ligne (clavier physique : web, ou clavier branché sur mobile).
///
/// À poser autour du formulaire, avec la même action que son bouton
/// principal ; [onSubmit] à `null` (envoi en cours) neutralise la touche.
/// Rien ne change pour un champ multiligne (Entrée y reste un saut de ligne),
/// pour un bouton qui a le focus (Entrée l'active, lui), ni pour le clavier
/// virtuel d'un téléphone, qui n'émet pas de touche.
class SubmitOnEnter extends StatelessWidget {
  const SubmitOnEnter({super.key, required this.onSubmit, required this.child});

  final VoidCallback? onSubmit;
  final Widget child;

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key != LogicalKeyboardKey.enter &&
        key != LogicalKeyboardKey.numpadEnter) {
      return KeyEventResult.ignored;
    }
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isShiftPressed ||
        keyboard.isControlPressed ||
        keyboard.isAltPressed ||
        keyboard.isMetaPressed) {
      return KeyEventResult.ignored;
    }
    final focused = FocusManager.instance.primaryFocus?.context;
    if (focused == null) return KeyEventResult.ignored;
    final field = focused.findAncestorWidgetOfExactType<EditableText>();
    if (field == null || field.maxLines != 1 || field.readOnly) {
      return KeyEventResult.ignored;
    }
    if (focused.findAncestorWidgetOfExactType<NoSubmitOnEnter>() != null) {
      return KeyEventResult.ignored;
    }
    final submit = onSubmit;
    if (submit == null) return KeyEventResult.ignored;
    submit();
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: _onKey,
      child: child,
    );
  }
}

/// Variante pour un dialogue à champs de saisie : Entrée dans un champ d'une
/// ligne actionne le bouton principal du dialogue, c'est-à-dire le dernier de
/// ses boutons d'action (« Enregistrer », « Activer »…). Si ce bouton est
/// désactivé (envoi en cours), la touche est sans effet.
class SubmitDialogOnEnter extends StatelessWidget {
  const SubmitDialogOnEnter({super.key, required this.child});

  final Widget child;

  static void _pressPrimaryButton(BuildContext context) {
    ButtonStyleButton? primary;
    void visit(Element element) {
      final widget = element.widget;
      if (widget is TextButton ||
          widget is FilledButton ||
          widget is ElevatedButton ||
          widget is OutlinedButton) {
        primary = widget as ButtonStyleButton;
      }
      element.visitChildren(visit);
    }

    (context as Element).visitChildren(visit);
    primary?.onPressed?.call();
  }

  @override
  Widget build(BuildContext context) => SubmitOnEnter(
        onSubmit: () => _pressPrimaryButton(context),
        child: child,
      );
}

/// Soustrait un champ à [SubmitOnEnter] : Entrée y garde son rôle propre
/// (choisir la suggestion d'une liste d'autocomplétion, par exemple).
class NoSubmitOnEnter extends StatelessWidget {
  const NoSubmitOnEnter({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}
