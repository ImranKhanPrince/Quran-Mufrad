import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/widgets.dart';

import '../../core/core.dart';
import '../../l10n/l10n.dart';
import '../../ui/theme/theme.dart';
import '../../ui/widgets/widgets.dart';
import '../word/know_rows.dart' show textWidth;
import 'library_filter.dart';

/// Everything the user can set in the Library, shared by the header of the
/// smaller layouts and the desktop's filter pane.
class LibraryControls {
  const LibraryControls({
    required this.view,
    required this.filter,
    required this.counts,
    required this.summary,
    required this.isEmpty,
    required this.search,
    required this.searchFocus,
    required this.onView,
    required this.onFilter,
  });

  final LibraryView view;
  final LibraryFilter filter;
  final LibraryCounts counts;

  /// "14 words from 11 roots".
  final String summary;

  /// Nothing collected yet: there is nothing to search or filter.
  final bool isEmpty;
  final TextEditingController search;
  final FocusNode searchFocus;
  final ValueChanged<LibraryView> onView;
  final ValueChanged<LibraryFilter> onFilter;

  String get title => view == LibraryView.words ? l10n.library.myWords : l10n.library.myRoots;

  /// The filters are about words, so the list of roots does without them.
  bool get hasFilters => view == LibraryView.words && !isEmpty;

  /// What the list shows, for the bar above it on the desktop.
  String get listTitle {
    if (view == LibraryView.roots) return l10n.library.allRoots;
    return l10n.library.listTitle(
      status: filter.status == StatusFilter.all ? null : filter.status.label,
      missing: [
        for (final flag in Flag.values)
          if (filter.missing.contains(flag)) flag,
      ],
    );
  }

  Widget _views({double? width}) => SegmentedControl<LibraryView>(
    segments: {
      LibraryView.words: l10n.library.wordsView,
      LibraryView.roots: l10n.library.rootsView,
    },
    value: view,
    onChanged: onView,
    width: width,
  );

  Widget get _field => SearchField(
    controller: search,
    focusNode: searchFocus,
    hint: l10n.library.searchHint,
    onChanged: (text) => onFilter(filter.copyWith(search: text)),
  );
}

/// Title, Words / Roots, search and the filter chips above the list.
class LibraryHeader extends StatelessWidget {
  const LibraryHeader(
    this.controls, {
    super.key,
    required this.wide,
    required this.gutter,
    required this.top,
  });

  final LibraryControls controls;

  /// 600 or more of column width: more air, and all chips together. Below that
  /// status and "Missing" have a line each.
  final bool wide;
  final double gutter;
  final double top;

  @override
  Widget build(BuildContext context) {
    final filter = controls.filter;
    List<AppChip> status({bool dense = false}) => [
      for (final s in StatusFilter.values)
        AppChip(
          s.label,
          count: controls.counts.of(s),
          selected: filter.status == s,
          singleChoice: true,
          dense: dense,
          onTap: () => controls.onFilter(filter.copyWith(status: s)),
        ),
    ];
    List<AppChip> missing({bool dense = false}) => [
      for (final flag in Flag.values)
        AppChip(
          l10n.common.flag(flag),
          count: controls.counts.missing(flag),
          dash: true,
          selected: filter.missing.contains(flag),
          dense: dense,
          onTap: () => controls.onFilter(filter.toggleMissing(flag)),
        ),
    ];
    Widget inGutter(Widget child) => Padding(
      padding: EdgeInsets.symmetric(horizontal: gutter),
      child: child,
    );
    return Padding(
      padding: EdgeInsets.only(top: top),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          inGutter(
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    // Smaller where large text leaves it too little room.
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        controls.title,
                        maxLines: 1,
                        softWrap: false,
                        style: AppType.title,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpace.s12),
                controls._views(),
              ],
            ),
          ),
          if (!controls.isEmpty) ...[
            inGutter(_Summary(controls.summary)),
            SizedBox(height: wide ? 16 : 12),
            inGutter(controls._field),
            if (!controls.hasFilters)
              SizedBox(height: wide ? 16 : 12)
            else if (wide) ...[
              const SizedBox(height: 14),
              inGutter(
                Wrap(
                  spacing: 22,
                  runSpacing: 8,
                  children: [
                    Wrap(spacing: 7, runSpacing: 8, children: status()),
                    Wrap(
                      spacing: 7,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [_MissingLabel(l10n.library.missing), ...missing()],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ] else ...[
              // The rows are 4 higher than their chips on both sides.
              const SizedBox(height: 6),
              _ChipRow(status, gutter: gutter),
              _ChipRow(missing, gutter: gutter, hasLabel: true),
              const SizedBox(height: 8),
            ],
            inGutter(const Hairline()),
          ],
        ],
      ),
    );
  }
}

class _MissingLabel extends StatelessWidget {
  const _MissingLabel(this.text);

  static const double gap = 3;

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: gap),
    child: Text(text, style: AppType.label.on(AppColors.of(context).t3)),
  );
}

/// Chips on one line, whatever their counts: closer together if they do not
/// fit, then with the shorter word before them, and if that is not enough the
/// line scrolls sideways, up to the edges of the column. It is as high as a
/// touch target.
class _ChipRow extends StatelessWidget {
  const _ChipRow(this.chips, {required this.gutter, this.hasLabel = false});

  /// How far the last chip may reach into the gutter before they move closer.
  static const double _intoGutter = 8;

  final List<AppChip> Function({bool dense}) chips;
  final double gutter;

  /// Whether "Missing" stands before them.
  final bool hasLabel;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      const spacing = 7.0;
      const denseSpacing = 5.0;
      var chips = this.chips();
      var label = l10n.library.missing;
      double widthWith(double spacing) => [
        if (hasLabel) textWidth(context, label, AppType.label) + _MissingLabel.gap + spacing,
        for (final chip in chips) chip.widthIn(context),
        spacing * (chips.length - 1),
      ].fold(0.0, (sum, part) => sum + part);
      final room = box.maxWidth - 2 * gutter + _intoGutter;
      final dense = widthWith(spacing) > room;
      if (dense) {
        chips = this.chips(dense: true);
        if (hasLabel && widthWith(denseSpacing) > room) label = l10n.library.missingShort;
      }
      return SizedBox(
        height: scaled(context, 36) + 8,
        child: ScrollConfiguration(
          // In a narrow browser window the mouse drags it too.
          behavior: ScrollConfiguration.of(
            context,
          ).copyWith(dragDevices: PointerDeviceKind.values.toSet(), scrollbars: false),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(horizontal: gutter),
            child: Row(
              spacing: dense ? denseSpacing : spacing,
              children: [if (hasLabel) _MissingLabel(label), ...chips],
            ),
          ),
        ),
      );
    },
  );
}

/// The same controls as a pane beside the list, on the desktop.
class LibraryPane extends StatelessWidget {
  const LibraryPane(this.controls, {super.key});

  final LibraryControls controls;

  @override
  Widget build(BuildContext context) {
    final filter = controls.filter;
    const inset = EdgeInsets.symmetric(horizontal: 12);
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 14,
      ).add(EdgeInsets.only(top: MediaQuery.paddingOf(context).top)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: inset,
            child: Semantics(header: true, child: Text(controls.title, style: AppType.titlePane)),
          ),
          if (controls.isEmpty)
            const SizedBox(height: 14)
          else
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 2, 12, 14),
              child: _Summary(controls.summary),
            ),
          LayoutBuilder(builder: (context, box) => controls._views(width: box.maxWidth)),
          if (!controls.isEmpty) ...[
            const SizedBox(height: 10),
            controls._field,
            const SizedBox(height: 14),
          ],
          if (controls.hasFilters) ...[
            for (final s in StatusFilter.values)
              _FilterRow(
                s.label,
                count: controls.counts.of(s),
                selected: filter.status == s,
                onTap: () => controls.onFilter(filter.copyWith(status: s)),
              ),
            const SizedBox(height: 10),
            const Hairline(),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 16, 12, 4),
              child: Text(l10n.library.missing, style: AppType.label.on(AppColors.of(context).t3)),
            ),
            for (final flag in Flag.values)
              _FilterRow(
                l10n.common.flag(flag),
                count: controls.counts.missing(flag),
                missing: true,
                selected: filter.missing.contains(flag),
                onTap: () => controls.onFilter(filter.toggleMissing(flag)),
              ),
          ],
        ],
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary(this.text);

  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(text, style: AppType.sys.copyWith(height: 18 / 14).on(AppColors.of(context).t3));
}

class _FilterRow extends StatelessWidget {
  const _FilterRow(
    this.label, {
    required this.count,
    required this.selected,
    required this.onTap,
    this.missing = false,
  });

  final String label;
  final int count;
  final bool selected;

  /// One of the "Missing" filters: with the "not yet" dash, and independent
  /// of the others.
  final bool missing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Tappable(
      onTap: onTap,
      selected: selected,
      inGroup: !missing,
      toggled: missing ? selected : null,
      focusOffset: -2,
      child: Container(
        height: scaled(context, AppSpace.minTarget),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          children: [
            if (missing) ...[
              SizedBox(width: 6, height: 2, child: ColoredBox(color: c.mark)),
              const SizedBox(width: 10),
            ],
            Expanded(child: Text(label, style: AppType.body.weight(selected ? 600 : 500))),
            Text(l10n.library.filterCount(count), style: AppType.body.weight(400).on(c.t3)),
          ],
        ),
      ),
    );
  }
}
