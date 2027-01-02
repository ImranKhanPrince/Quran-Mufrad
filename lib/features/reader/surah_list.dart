import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../../l10n/l10n.dart';
import '../../ui/shell/shell.dart';
import '../../ui/theme/theme.dart';
import '../../ui/widgets/widgets.dart';
import '../word/know_rows.dart' show textWidth;
import 'surah_search.dart';

/// The list of surahs with its search (design spec 9.2, "Surahs").
///
/// With [onBack] it is a page, or a pane over the word pane: back link,
/// title, search, rows of 60. Without, it is the desktop's list that is
/// always open: search and rows of 56.
class SurahList extends StatefulWidget {
  const SurahList({
    super.key,
    required this.current,
    required this.ayah,
    required this.onPick,
    this.onBack,
  });

  /// Number of the surah in the reader.
  final int current;

  /// The ayah the user is at.
  final ValueListenable<int> ayah;

  /// Called with a surah, and an ayah when a place such as "2:255" was
  /// typed.
  final void Function(int surah, int? ayah) onPick;
  final VoidCallback? onBack;

  @override
  State<SurahList> createState() => _SurahListState();
}

class _SurahListState extends State<SurahList> with FollowsDataLanguage {
  final TextEditingController _query = TextEditingController();
  ScrollController? _scroll;
  double _rowHeight = 0;
  late List<SurahHit> _hits;

  bool get _isPage => widget.onBack != null;

  @override
  void initState() {
    super.initState();
    _query.addListener(_search);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _rowHeight = scaled(context, _isPage ? 60 : 56).roundToDouble();
    _hits = searchSurahs(AppScope.of(context).repo.surahs, _query.text);
    // Starts with the current surah in view, two rows from the top.
    _scroll ??= ScrollController(
      initialScrollOffset: math.max(0, (widget.current - 3) * _rowHeight),
    );
  }

  @override
  void didUpdateWidget(SurahList old) {
    super.didUpdateWidget(old);
    if (old.current == widget.current) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _showCurrent());
  }

  @override
  void dispose() {
    _query.dispose();
    _scroll?.dispose();
    super.dispose();
  }

  void _search() {
    final hits = searchSurahs(AppScope.of(context).repo.surahs, _query.text);
    if (listEquals(hits, _hits)) return;
    setState(() => _hits = hits);
    if (_scroll!.hasClients) _scroll!.jumpTo(0);
    if (_query.text.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _showCurrent());
    }
  }

  /// What was typed may be a name or a meaning in the language that is gone.
  @override
  void onDataLanguage() =>
      setState(() => _hits = searchSurahs(AppScope.of(context).repo.surahs, _query.text));

  void _showCurrent() {
    if (!mounted || !_scroll!.hasClients || _query.text.isNotEmpty) return;
    final position = _scroll!.position;
    final top = (widget.current - 1) * _rowHeight;
    if (top >= position.pixels &&
        top + _rowHeight <= position.pixels + position.viewportDimension) {
      return;
    }
    position.jumpTo(
      (top - 2 * _rowHeight).clamp(position.minScrollExtent, position.maxScrollExtent),
    );
  }

  void _pick(SurahHit hit) {
    widget.onPick(hit.surah.number, hit.ayah);
    if (!_isPage && mounted) _query.clear();
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final padding = MediaQuery.paddingOf(context);
    final field = SearchField(
      hint: l10n.reader.surahHint,
      controller: _query,
      onSubmitted: (_) {
        if (_query.text.trim().isNotEmpty && _hits.isNotEmpty) _pick(_hits.first);
      },
    );
    final Widget list = _hits.isEmpty
        ? EmptyState(l10n.reader.noSurah)
        : ListView.builder(
            controller: _scroll,
            padding: _isPage
                ? EdgeInsets.fromLTRB(14, 8, 14, 8 + padding.bottom)
                : const EdgeInsets.all(8),
            itemExtent: _rowHeight,
            itemCount: _hits.length,
            itemBuilder: (context, index) => _SurahRow(
              hit: _hits[index],
              isCurrent: _hits[index].surah.number == widget.current,
              at: widget.ayah,
              onTap: () => _pick(_hits[index]),
            ),
          );

    return ColoredBox(
      color: c.bg,
      child: Padding(
        padding: EdgeInsets.only(top: padding.top),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_isPage) ...[
              Container(
                height: scaled(context, 48).roundToDouble(),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                alignment: Alignment.centerLeft,
                child: ValueListenableBuilder(
                  valueListenable: widget.ayah,
                  builder: (context, ayah, _) =>
                      BackLink(l10n.common.place(widget.current, ayah), onTap: widget.onBack),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Semantics(
                  header: true,
                  child: Text(l10n.reader.surahs, style: AppType.title),
                ),
              ),
              Padding(padding: const EdgeInsets.fromLTRB(20, 12, 20, 0), child: field),
            ] else ...[
              Container(
                height: scaled(context, 56).roundToDouble() - 1,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                alignment: Alignment.center,
                child: field,
              ),
              const Hairline(),
            ],
            Expanded(child: list),
          ],
        ),
      ),
    );
  }
}

/// Number, name over meaning and length, Arabic name.
class _SurahRow extends StatelessWidget {
  const _SurahRow({
    required this.hit,
    required this.isCurrent,
    required this.at,
    required this.onTap,
  });

  final SurahHit hit;
  final bool isCurrent;
  final ValueListenable<int> at;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final surah = hit.surah;
    Widget details(int? ayah) => LayoutBuilder(
      builder: (context, box) {
        final facts = l10n.reader.surahRow(surah.meaning, surah.ayahCount, ayah: ayah);
        return Text(
          ayah != null || textWidth(context, facts, AppType.meta) <= box.maxWidth
              ? facts
              : l10n.reader.surahRowShort(surah.meaning, surah.ayahCount),
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          style: AppType.meta.on(c.t3),
        );
      },
    );
    return Tappable(
      onTap: onTap,
      selected: isCurrent,
      focusOffset: -2,
      child: Row(
        children: [
          SizedBox(
            width: scaled(context, 22),
            child: Text(
              l10n.common.number(surah.number),
              textAlign: TextAlign.right,
              softWrap: false,
              style: AppType.action.weight(400).on(c.t3),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  surah.name,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: isCurrent ? AppType.body.weight(600) : AppType.body,
                ),
                if (hit.ayah == null && isCurrent)
                  ValueListenableBuilder(
                    valueListenable: at,
                    builder: (context, ayah, _) => details(ayah),
                  )
                else
                  details(hit.ayah),
              ],
            ),
          ),
          const SizedBox(width: 6),
          ArabicText(surah.nameAr, size: 21, color: isCurrent ? c.t1 : c.t2),
          const SizedBox(width: 10),
        ],
      ),
    );
  }
}
