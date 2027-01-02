import 'package:flutter/widgets.dart';

import '../../core/core.dart';
import '../../l10n/l10n.dart';
import '../../ui/shell/shell.dart';
import '../../ui/theme/theme.dart';
import '../../ui/widgets/widgets.dart';
import 'dictionary_rows.dart';
import 'list_parts.dart';

/// One root of the dictionary (design spec 16.2). It follows the store, and
/// builds again only when something it shows has changed.
class RootListRow extends StatefulWidget {
  const RootListRow(this.row, {super.key, required this.onTap});

  final RootRow row;
  final VoidCallback onTap;

  @override
  State<RootListRow> createState() => _RootListRowState();
}

class _RootListRowState extends State<RootListRow> with WhileVisible {
  UserStore? _store;
  late RootStatus _status;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final store = AppScope.of(context).store;
    if (store != _store) {
      _store = store;
      _status = rootStatusOf(store, widget.row.root);
    }
    followWhileVisible(store.changes, _onChange);
  }

  @override
  void didUpdateWidget(RootListRow old) {
    super.didUpdateWidget(old);
    if (old.row.root != widget.row.root) _status = rootStatusOf(_store!, widget.row.root);
  }

  void _onChange() {
    final status = rootStatusOf(_store!, widget.row.root);
    if (status != _status) setState(() => _status = status);
  }

  @override
  Widget build(BuildContext context) {
    final RootRow(:root, :via, :matched) = widget.row;
    final dictionary = RootDictionary.of(_store!.repo);
    // A root found through one of its words says so, also when it has a note.
    final showNote = _status.note.isNotEmpty && via == null;
    final meanings = via != null
        ? _Meanings(
            matched.gloss,
            also: matched.also,
            others: matched.also.isEmpty ? otherGlosses(dictionary, root, via) : '',
          )
        : showNote
        ? _Meanings(_status.note)
        : _Meanings('', others: dictionary.summaryOf(root));
    final figures = rootFigures(root, _status.collected);
    final state = _status.known
        ? l10n.dictionary.rootKnown
        : _status.collected > 0
        ? l10n.dictionary.rootNotKnown
        : '';
    return ListRow(
      onTap: widget.onTap,
      semanticLabel: l10n.dictionary.rootRowSpoken(
        root: root.spaced,
        word: via?.text,
        meanings: meanings.spoken,
        figures: rootFiguresSpoken(root, _status.collected),
        state: state,
      ),
      title: meanings,
      detail: _Detail(figures),
      arabic: ArabicText(root.spaced, size: ListRow.arabicSize),
      beside: via?.text,
      mark: SingleFlagMark(rootMarkOf(_status), Flag.root),
    );
  }
}

/// A word without a root among the results of a search, with its own mark.
class WordListRow extends StatelessWidget {
  const WordListRow(this.row, {super.key, required this.onTap});

  final WordRow row;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final WordRow(:lemma, :matched) = row;
    final figures = wordFigures(lemma);
    final meanings = _Meanings(matched.gloss, also: matched.also);
    return ValueListenableBuilder(
      valueListenable: AppScope.of(context).store.watch(lemma),
      builder: (context, mark, _) => ListRow(
        onTap: onTap,
        semanticLabel: l10n.dictionary.wordRowSpoken(
          word: lemma.text,
          meanings: meanings.spoken,
          figures: wordFiguresSpoken(lemma),
          mark: describeMark(mark),
        ),
        title: meanings,
        detail: _Detail(figures),
        arabic: ArabicWord(lemma.text, size: ListRow.arabicSize),
        mark: FlagMark(mark, listRow: true),
      ),
    );
  }
}

/// First line of a row: in full ink what the search found, or the user's own
/// note, then the other meanings of the root.
class _Meanings extends StatelessWidget {
  const _Meanings(this.first, {this.also = '', this.others = ''});

  final String first;

  /// See [MatchedMeaning]. Always in view: a long gloss gives way to it.
  final String also;
  final String others;

  String get _also =>
      also.isEmpty ? '' : l10n.dictionary.alsoMatched(also, afterGloss: first.isNotEmpty);
  String get _others => others.isEmpty ? '' : '${first.isEmpty ? '' : ', '}$others';

  String get spoken => '$first$_also$_others';

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    Widget line(String text, [String quieter = '']) => Text.rich(
      TextSpan(
        text: text,
        style: AppType.rowTitle.on(c.t1),
        children: [
          TextSpan(
            text: quieter,
            style: TextStyle(color: c.t2),
          ),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
    if (also.isEmpty) return line(first, _others);
    return LayoutBuilder(
      builder: (context, constraints) => Row(
        children: [
          Flexible(child: line(first)),
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: constraints.maxWidth),
            child: line(_also),
          ),
        ],
      ),
    );
  }
}

/// The figures under the meanings. In Bangla they are wider, and a narrow row
/// has the height for a second line of them.
class _Detail extends StatelessWidget {
  const _Detail(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    maxLines: appLanguage.value == AppLanguage.bn ? 2 : 1,
    overflow: TextOverflow.ellipsis,
    style: AppType.meta.on(AppColors.of(context).t3),
  );
}
