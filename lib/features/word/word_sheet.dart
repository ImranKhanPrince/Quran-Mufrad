import 'dart:math' as math;

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../ui/shell/shell.dart';
import '../../ui/theme/theme.dart';
import 'word_controller.dart';
import 'word_panel.dart';

/// The word panel as a bottom sheet, for windows without a side pane (below
/// 760; design spec 7.4, "Phone sheet").
///
/// Put it on top in the page's `Stack`, filling the page:
///
/// ```dart
/// Stack(children: [
///   list,
///   if (!window.hasWordPane)
///     Positioned.fill(child: WordSheet(controller: words, onHeight: (h) => …)),
/// ])
/// ```
///
/// It opens when the controller has a word and closes when it has none:
/// `controller.open(word)`, `controller.close()`. The rest is done here: the
/// slide, dragging, closing below 40%, back, covering the bottom bar, and
/// growing while a note is edited. What it does not cover stays usable.
class WordSheet extends StatefulWidget {
  const WordSheet({super.key, required this.controller, this.onHeight});

  final WordController controller;

  /// Tells how much of the page the open sheet covers, in pixels, whenever
  /// that changes; 0 as soon as it begins to close. Never called during
  /// layout or build. Use it for the bottom padding of the list behind it.
  final ValueChanged<double>? onHeight;

  /// Share of the page's height it opens at.
  static const double openExtent = 0.56;
  static const double fullExtent = 0.92;

  /// Dragged below this it closes.
  static const double closeExtent = 0.40;

  /// The widest it gets, from 600 wide.
  static const double maxWidth = 560;

  @override
  State<WordSheet> createState() => _WordSheetState();
}

class _WordSheetState extends State<WordSheet> with SingleTickerProviderStateMixin {
  late final AnimationController _slide = AnimationController(vsync: this)
    ..addStatusListener(_onSlide);
  late final CurvedAnimation _position = CurvedAnimation(
    parent: _slide,
    curve: AppMotion.sheetOpen.curve,
    reverseCurve: AppMotion.sheetClose.curve.flipped,
  );
  final DraggableScrollableController _sheet = DraggableScrollableController();

  late AppNav _nav;
  bool _open = false;
  double _extent = WordSheet.openExtent;
  double _pageHeight = 0;
  double _reported = 0;

  /// Where the sheet stood before it grew for a note.
  double? _extentBeforeEditing;

  WordController get _controller => widget.controller;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _nav = AppNav.of(context);
    _slide
      ..duration = AppMotion.sheetOpen.of(context)
      ..reverseDuration = AppMotion.sheetClose.of(context);
    _growForKeyboard();
  }

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onController);
    if (_controller.word != null) {
      // A window that was resized with a word open: no need to slide.
      _open = true;
      _slide.value = 1;
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted && _open) _nav.setChromeHidden(true);
      });
    }
  }

  @override
  void didUpdateWidget(WordSheet old) {
    super.didUpdateWidget(old);
    if (old.controller == widget.controller) return;
    old.controller.removeListener(_onController);
    _controller.addListener(_onController);
    _onController();
  }

  @override
  void dispose() {
    _controller.removeListener(_onController);
    if (_open || !_slide.isDismissed) _nav.setChromeHidden(false);
    _position.dispose();
    _slide.dispose();
    _sheet.dispose();
    super.dispose();
  }

  void _onController() {
    final open = _controller.word != null;
    if (open != _open) {
      setState(() => _open = open);
      if (open) {
        if (_slide.isDismissed) _extent = WordSheet.openExtent;
        _nav.setChromeHidden(true);
        _slide.forward();
      } else {
        _extentBeforeEditing = null;
        _slide.reverse();
      }
      _report();
    }
    _growForKeyboard();
  }

  void _onSlide(AnimationStatus status) {
    if (status != AnimationStatus.dismissed || _open) return;
    _nav.setChromeHidden(false);
    if (mounted) setState(() {});
  }

  /// While a note is edited with the on-screen keyboard the sheet stands at
  /// its full height; after that it returns to where it was.
  void _growForKeyboard() {
    final before = _extentBeforeEditing;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    if (before == null && _controller.isEditing && keyboard) {
      _extentBeforeEditing = _extent;
      _moveTo(WordSheet.fullExtent);
    } else if (before != null && !_controller.isEditing) {
      _extentBeforeEditing = null;
      _moveTo(before);
    }
  }

  void _moveTo(double extent) {
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_open || !_sheet.isAttached) return;
      final duration = AppMotion.sheetOpen.of(context);
      if (duration == Duration.zero) {
        _sheet.jumpTo(extent);
      } else {
        _sheet.animateTo(extent, duration: duration, curve: AppMotion.sheetOpen.curve);
      }
    });
    SchedulerBinding.instance.ensureVisualUpdate();
  }

  bool _onExtent(DraggableScrollableNotification notification) {
    _extent = notification.extent;
    if (_open && _extent < WordSheet.closeExtent - 0.001) {
      _controller.close();
    } else {
      _report();
    }
    return true;
  }

  void _report() {
    final height = _open ? _extent * _pageHeight : 0.0;
    if (height == _reported || widget.onHeight == null) return;
    _reported = height;
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onHeight?.call(_reported);
      });
    } else {
      widget.onHeight!(height);
    }
  }

  void _onBack(bool didPop, Object? result) {
    if (!didPop && !_controller.endEditing()) _controller.close();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_open,
    onPopInvokedWithResult: _onBack,
    child: LayoutBuilder(
      builder: (context, constraints) {
        if (_pageHeight != constraints.maxHeight) {
          _pageHeight = constraints.maxHeight;
          _report();
        }
        if (!_open && _slide.isDismissed) return const SizedBox.expand();
        return IgnorePointer(
          ignoring: !_open,
          child: AnimatedBuilder(
            animation: _position,
            builder: (context, child) => Transform.translate(
              offset: Offset(0, (1 - _position.value) * _extent * _pageHeight),
              child: child,
            ),
            child: Align(
              alignment: Alignment.bottomCenter,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: WindowClass.of(context).isCompact
                      ? double.infinity
                      : math.min(constraints.maxWidth, WordSheet.maxWidth),
                ),
                child: NotificationListener<DraggableScrollableNotification>(
                  onNotification: _onExtent,
                  child: DraggableScrollableSheet(
                    controller: _sheet,
                    initialChildSize: WordSheet.openExtent,
                    // Below the closing point, so that it can be passed.
                    minChildSize: WordSheet.closeExtent - 0.05,
                    maxChildSize: WordSheet.fullExtent,
                    builder: (context, scroll) => _Surface(
                      child: WordPanel(controller: _controller, scrollController: scroll),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
}

/// Rounded top, 1px line, and in the light theme the app's only shadow.
class _Surface extends StatelessWidget {
  const _Surface({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    const corner = Radius.circular(AppRadius.sheet);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.border,
        borderRadius: const BorderRadius.vertical(top: corner),
        boxShadow: c.sheetShadow,
      ),
      child: Padding(
        padding: const EdgeInsets.only(top: 1),
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(top: corner),
          // Dragging with a mouse works too, in a narrow browser window.
          child: ScrollConfiguration(
            behavior: ScrollConfiguration.of(
              context,
            ).copyWith(dragDevices: PointerDeviceKind.values.toSet(), scrollbars: false),
            child: child,
          ),
        ),
      ),
    );
  }
}
