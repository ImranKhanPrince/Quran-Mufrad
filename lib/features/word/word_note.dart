import 'dart:async';

import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/l10n.dart';
import '../../ui/theme/theme.dart';
import '../../ui/widgets/widgets.dart';
import 'tuck.dart';
import 'word_controller.dart';

/// One of the user's own notes: text with a pencil behind its last word. A
/// tap anywhere on it turns it into a field in the same place, which saves
/// when the focus leaves.
class WordNote extends StatefulWidget {
  const WordNote({
    super.key,
    required this.controller,
    required this.text,
    required this.hint,
    required this.name,
    required this.onSave,
    this.minHeight = 0,
    this.reach = 0,
    this.shortHint,
    this.frame,
  });

  final WordController controller;

  /// The note, or empty.
  final String text;

  /// Shown when there is no note: "Add what this root means".
  final String hint;

  /// What screen readers call it: "Root note".
  final String name;

  /// Called with the new text, only if it changed.
  final ValueChanged<String> onSave;

  final double minHeight;

  /// How far the target reaches up over what stands above the note.
  final double reach;

  /// Shown in place of [hint] where there is little room. The field and
  /// screen readers keep [hint].
  final String? shortHint;

  /// Puts the note, or its field while [editing], in its place, for a note
  /// that stands somewhere else than its field.
  final Widget Function(BuildContext context, Widget child, {required bool editing})? frame;

  /// How a hint is set, 14 / 20.
  static TextStyle get hintStyle => AppType.sys.copyWith(height: 20 / 14);

  /// From the middle of a one-line hint down to its baseline.
  static double hintBaseline(BuildContext context) => scaled(context, 20) * 0.28;

  @override
  State<WordNote> createState() => _WordNoteState();
}

class _WordNoteState extends State<WordNote> with WidgetsBindingObserver {
  final TextEditingController _field = TextEditingController();
  final FocusNode _focus = FocusNode(debugLabel: 'note');
  bool _editing = false;
  Offset? _downOutside;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocus);
    WidgetsBinding.instance.addObserver(this);
  }

  /// The system may end the app without another word, so save now.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_editing && state != AppLifecycleState.resumed) _store();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (_editing) {
      // Saving tells other widgets, which must wait until this frame is over.
      final text = _field.text.trim();
      final WordNote(:onSave, :controller, text: before) = widget;
      _editing = false;
      scheduleMicrotask(() {
        if (text != before) onSave(text);
        controller.endEditing();
      });
    }
    _focus.dispose();
    _field.dispose();
    super.dispose();
  }

  void _edit() {
    _field.value = TextEditingValue(
      text: widget.text,
      selection: TextSelection.collapsed(offset: widget.text.length),
    );
    widget.controller.beginEditing(_finish);
    setState(() => _editing = true);
    _focus.requestFocus();
  }

  void _store() {
    final text = _field.text.trim();
    if (text != widget.text) widget.onSave(text);
  }

  /// Only ever called through the controller, which owns the editing state.
  void _finish() {
    if (!_editing) return;
    _editing = false;
    _store();
    if (mounted) setState(() {});
  }

  void _onFocus() {
    if (!_focus.hasFocus && _editing) widget.controller.endEditing();
  }

  /// A tap elsewhere ends editing; scrolling the panel does not.
  void _onUpOutside(PointerUpEvent event) {
    final down = _downOutside;
    if (down != null && (event.position - down).distance < kTouchSlop) {
      widget.controller.endEditing();
    }
  }

  @override
  Widget build(BuildContext context) {
    final child = _editing ? _buildField(context) : _buildNote(context);
    return widget.frame?.call(context, child, editing: _editing) ?? child;
  }

  Widget _buildNote(BuildContext context) {
    final c = AppColors.of(context);
    final empty = widget.text.isEmpty;
    final text = _NoteText(
      empty ? widget.shortHint ?? widget.hint : widget.text,
      style: empty ? WordNote.hintStyle.on(c.t3) : AppType.note.on(c.t2),
    );
    return Tuck(
      top: widget.reach,
      child: Tappable.builder(
        onTap: _edit,
        radius: AppRadius.row,
        semanticLabel: empty ? widget.hint : l10n.word.editNote(widget.name, widget.text),
        builder: (context, state) => Padding(
          padding: EdgeInsets.only(top: widget.reach),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              if (state.active)
                Positioned(
                  left: -6,
                  right: -6,
                  top: 0,
                  bottom: 0,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: c.sunken,
                      borderRadius: BorderRadius.circular(AppRadius.row),
                    ),
                  ),
                ),
              ConstrainedBox(
                constraints: BoxConstraints(minHeight: widget.minHeight),
                child: Align(alignment: Alignment.centerLeft, heightFactor: 1, child: text),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildField(BuildContext context) {
    final c = AppColors.of(context);
    final style = AppType.note.copyWith(fontFamilyFallback: AppType.typedFallback);
    final keyboardUser = FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): widget.controller.endEditing},
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 2),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(
          color: c.sunken,
          borderRadius: BorderRadius.circular(AppRadius.control),
        ),
        // Always present: adding it later would put a new parent above the
        // TextField and give it a new state with no connection to the keyboard.
        foregroundDecoration: BoxDecoration(
          border: Border.all(color: keyboardUser ? c.gold : const Color(0x00000000), width: 2),
          borderRadius: BorderRadius.circular(AppRadius.control),
        ),
        child: Semantics(
          label: widget.name,
          child: TextField(
            controller: _field,
            focusNode: _focus,
            maxLines: null,
            keyboardType: TextInputType.multiline,
            textCapitalization: TextCapitalization.none,
            cursorColor: c.t1,
            cursorWidth: 1.5,
            // The panel itself keeps the whole field above the keyboard.
            scrollPadding: const EdgeInsets.all(28),
            onTapOutside: (event) => _downOutside = event.position,
            onTapUpOutside: _onUpOutside,
            style: style.on(c.t1),
            decoration: InputDecoration.collapsed(
              hintText: widget.hint,
              hintStyle: WordNote.hintStyle.on(c.t3),
              hintMaxLines: 3,
            ),
          ),
        ),
      ),
    );
  }
}

/// Text that ends in a pencil. The pencil never wraps to a line of its own.
class _NoteText extends StatelessWidget {
  const _NoteText(this.text, {required this.style});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final split = text.lastIndexOf(RegExp(r'\s')) + 1;
    TextSpan span(String part) => mixedSpan(context, part, style, arabicSize: 19);
    return Text.rich(
      TextSpan(
        style: style,
        children: [
          if (split > 0) span(text.substring(0, split)),
          WidgetSpan(
            alignment: PlaceholderAlignment.baseline,
            baseline: TextBaseline.alphabetic,
            child: Stack(
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 20),
                  // A widget inside text is scaled along with it.
                  child: Text.rich(span(text.substring(split)), textScaler: TextScaler.noScaling),
                ),
                Positioned(
                  right: 0,
                  bottom: 3.5,
                  child: AppIcon(AppIcons.pencil, color: AppColors.of(context).t3),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
