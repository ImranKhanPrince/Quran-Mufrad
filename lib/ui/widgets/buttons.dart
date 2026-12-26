import 'package:flutter/material.dart';

import '../shell/breakpoints.dart';
import '../theme/theme.dart';
import 'app_icon.dart';
import 'tappable.dart';

enum _ButtonKind { primary, outlined, quiet }

/// A full-size button (design spec 7.5). It fills the width it is given;
/// put it in an [Expanded] inside a row. One primary button per screen.
///
/// ```dart
/// AppButton.primary('Start', onTap: start)
/// AppButton.outlined('Mark remembered', onTap: remember, keyCap: 'R')
/// AppButton.quiet('Collected', icon: AppIcons.check, onTap: askToRemove)
/// ```
class AppButton extends StatelessWidget {
  const AppButton.primary(
    this.label, {
    super.key,
    required this.onTap,
    this.icon,
    this.keyCap,
    this.height,
    this.autofocus = false,
  }) : _kind = _ButtonKind.primary,
       danger = false;

  const AppButton.outlined(
    this.label, {
    super.key,
    required this.onTap,
    this.icon,
    this.keyCap,
    this.height,
    this.autofocus = false,
  }) : _kind = _ButtonKind.outlined,
       danger = false;

  /// [danger] is for the confirming button of a destructive dialog.
  const AppButton.quiet(
    this.label, {
    super.key,
    required this.onTap,
    this.icon,
    this.keyCap,
    this.height,
    this.danger = false,
    this.autofocus = false,
  }) : _kind = _ButtonKind.quiet;

  final String label;
  final VoidCallback? onTap;

  /// Shown before the label.
  final AppIconData? icon;

  /// Keyboard shortcut shown after the label from 1280 wide.
  final String? keyCap;

  /// Defaults to 48 on a phone and 46 elsewhere. Grows with the text size.
  final double? height;
  final bool danger;
  final bool autofocus;
  final _ButtonKind _kind;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final window = WindowClass.of(context);
    final primary = _kind == _ButtonKind.primary;
    final color = primary
        ? c.onAccent
        : danger
        ? c.danger
        : c.t1;
    final icon = this.icon;
    final keyCap = this.keyCap;
    return Tappable.builder(
      onTap: onTap,
      autofocus: autofocus,
      semanticLabel: label,
      builder: (context, state) => Container(
        height: scaled(context, height ?? (window.isCompact ? 48 : 46)),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: switch (_kind) {
            _ButtonKind.primary => state.active ? c.accentActive : c.accent,
            _ButtonKind.outlined => state.active ? c.sunken : null,
            _ButtonKind.quiet => state.active ? c.sunkenActive : c.sunken,
          },
          border: _kind == _ButtonKind.outlined ? Border.all(color: c.border) : null,
          borderRadius: BorderRadius.circular(AppRadius.control),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[AppIcon(icon, color: color), const SizedBox(width: 8)],
              Text(label, style: AppType.button.on(color)),
              if (keyCap != null && window.hasListPane) ...[
                const SizedBox(width: 10),
                KeyCap(keyCap, onAccent: primary),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// The name of a keyboard key. Show only from 1280 wide.
class KeyCap extends StatelessWidget {
  const KeyCap(this.label, {super.key, this.onAccent = false});

  final String label;

  /// Whether it stands on a primary button.
  final bool onAccent;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final color = onAccent ? c.onAccent.withValues(alpha: 0.7) : c.t3;
    return Container(
      constraints: const BoxConstraints(minWidth: 22),
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        border: Border.all(color: onAccent ? color : c.border),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: AppType.gloss.weight(500).copyWith(height: 18 / 13).on(color),
      ),
    );
  }
}

/// An underlined text action, 20 high with a 44 high target.
///
/// ```dart
/// TextLink('Reveal all', onTap: controller.revealAll)
/// ```
class TextLink extends StatelessWidget {
  const TextLink(this.label, {super.key, required this.onTap, this.semanticLabel});

  final String label;
  final VoidCallback? onTap;

  /// A fuller label for screen readers, e.g. "Show grammar".
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Tappable.builder(
      onTap: onTap,
      radius: 4,
      semanticLabel: semanticLabel,
      builder: (context, state) => Underlined(
        color: state.active ? c.t1 : c.outline,
        child: Text(label, style: AppType.action.on(c.t1), softWrap: false),
      ),
    );
  }
}

/// A 1px line under one line of [child] text, 4 below its baseline. Flutter
/// cannot offset a text decoration.
class Underlined extends StatelessWidget {
  const Underlined({super.key, required this.color, required this.child});

  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(foregroundPainter: _UnderlinePainter(color), child: child);
}

class _UnderlinePainter extends CustomPainter {
  const _UnderlinePainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) =>
      canvas.drawRect(Rect.fromLTWH(0, size.height - 2, size.width, 1), Paint()..color = color);

  @override
  bool shouldRepaint(_UnderlinePainter old) => old.color != color;
}
