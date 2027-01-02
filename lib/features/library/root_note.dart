import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/l10n.dart';
import '../../ui/theme/theme.dart';
import '../../ui/widgets/widgets.dart';

/// The user's note on what a root means, large, with a pencil behind its last
/// word. A tap turns it into a field in the same place, which saves when the
/// focus leaves, on Esc and on back.
///
/// The word panel has a smaller note of its own, tied to the open word.
class RootMeaningNote extends StatefulWidget {
  const RootMeaningNote({
    super.key,
    required this.text,
    required this.style,
    required this.arabicSize,
    required this.onSave,
    this.onEdit,
  });

  /// The note, or empty.
  final String text;
  final TextStyle style;

  /// Size of Arabic words inside the note.
  final double arabicSize;

  /// Called with the new text, only if it changed.
  final ValueChanged<String> onSave;

  /// Called when editing begins.
  final VoidCallback? onEdit;

  /// In the language that is on.
  static String get hint => l10n.common.addRootMeaning;

  @override
  State<RootMeaningNote> createState() => _RootMeaningNoteState();
}

class _RootMeaningNoteState extends State<RootMeaningNote> with WidgetsBindingObserver {
  final TextEditingController _field = TextEditingController();
  final FocusNode _focus = FocusNode(debugLabel: 'root meaning');
  bool _editing = false;
  double _keyboard = 0;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocus);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // On Android, back closes the keyboard without telling the app.
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    if (_keyboard > 0 && keyboard == 0 && _editing) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _focus.unfocus());
    }
    _keyboard = keyboard;
  }

  /// The system may end the app without another word, so save now.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_editing && state != AppLifecycleState.resumed) _save();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (_editing) {
      // Saving tells other widgets, which must wait until this frame is over.
      final text = _field.text.trim();
      final RootMeaningNote(:onSave, text: before) = widget;
      if (text != before) scheduleMicrotask(() => onSave(text));
    }
    _focus.dispose();
    _field.dispose();
    super.dispose();
  }

  void _edit() {
    widget.onEdit?.call();
    _field.value = TextEditingValue(
      text: widget.text,
      selection: TextSelection.collapsed(offset: widget.text.length),
    );
    setState(() => _editing = true);
    _focus.requestFocus();
  }

  void _save() {
    final text = _field.text.trim();
    if (text != widget.text) widget.onSave(text);
  }

  void _onFocus() {
    if (_focus.hasFocus || !_editing) return;
    _save();
    setState(() => _editing = false);
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_editing,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop && _editing) _focus.unfocus();
    },
    child: _editing ? _buildField(context) : _buildNote(context),
  );

  Widget _buildNote(BuildContext context) {
    final empty = widget.text.isEmpty;
    return Tappable(
      onTap: _edit,
      outset: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      semanticLabel: empty ? RootMeaningNote.hint : l10n.library.spokenRootNote(widget.text),
      child: _TextWithPencil(
        empty ? RootMeaningNote.hint : widget.text,
        style: empty ? widget.style.on(AppColors.of(context).t3) : widget.style,
        arabicSize: widget.arabicSize,
      ),
    );
  }

  Widget _buildField(BuildContext context) {
    final c = AppColors.of(context);
    final style = widget.style.copyWith(fontFamilyFallback: AppType.typedFallback);
    final keyboardUser = FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): _focus.unfocus},
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
          label: l10n.common.rootNote,
          child: TextField(
            controller: _field,
            focusNode: _focus,
            maxLines: null,
            keyboardType: TextInputType.multiline,
            textCapitalization: TextCapitalization.none,
            cursorColor: c.t1,
            cursorWidth: 1.5,
            onTapOutside: (_) => _focus.unfocus(),
            style: style.on(c.t1),
            decoration: InputDecoration.collapsed(
              hintText: RootMeaningNote.hint,
              hintStyle: style.on(c.t3),
              hintMaxLines: 3,
            ),
          ),
        ),
      ),
    );
  }
}

/// Text that ends in a pencil, which never wraps to a line of its own.
class _TextWithPencil extends StatelessWidget {
  const _TextWithPencil(this.text, {required this.style, required this.arabicSize});

  final String text;
  final TextStyle style;
  final double arabicSize;

  @override
  Widget build(BuildContext context) {
    final split = text.lastIndexOf(RegExp(r'\s')) + 1;
    TextSpan span(String part) => mixedSpan(context, part, style, arabicSize: arabicSize);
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
                  padding: const EdgeInsets.only(right: 22),
                  // A widget inside text is scaled along with it.
                  child: Text.rich(span(text.substring(split)), textScaler: TextScaler.noScaling),
                ),
                Positioned(
                  right: 0,
                  bottom: style.fontSize! * 0.26,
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
