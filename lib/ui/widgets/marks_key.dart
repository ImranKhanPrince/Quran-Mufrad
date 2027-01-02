import 'package:flutter/widgets.dart';

import '../../core/core.dart';
import '../../l10n/l10n.dart';
import '../theme/theme.dart';
import 'balanced_text.dart';
import 'flag_mark.dart';

/// "The marks": what each mark means (design spec 7.10). Shown in the word
/// panel until five words are collected, and in a dialog from the rail and
/// Settings (`AppNav.showMarksKey`).
class MarksKey extends StatelessWidget {
  const MarksKey({super.key});

  static List<(WordMark, String)> get _rows => [
    (FlagMark.allKnown, l10n.library.keyAllKnown),
    (
      const WordMark(status: WordStatus.learning, rootApplicable: true, familyApplicable: true),
      l10n.library.keyNoneKnown,
    ),
    (
      const WordMark(status: WordStatus.learning, root: true, meaning: true, rootApplicable: true),
      l10n.library.keyNoFamily,
    ),
    (const WordMark(status: WordStatus.remembered), l10n.common.remembered),
    (const WordMark(rootApplicable: true, familiarRoot: true), l10n.library.keyMetRoot),
  ];

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(l10n.library.marksKeyTitle, style: AppType.label.on(c.t3)),
        const SizedBox(height: 4),
        for (final (mark, text) in _rows) _KeyRow(mark: mark, text: text),
        _KeyRow(text: l10n.library.holdToCollect),
      ],
    );
  }
}

class _KeyRow extends StatelessWidget {
  const _KeyRow({this.mark, required this.text});

  final WordMark? mark;
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final mark = this.mark;
    final style = AppType.action.weight(400).on(c.t2);
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: scaled(context, 28)),
      // Bangla sentences take two lines where text is large. The air keeps the
      // rows apart then; a row of one line is not made higher by it.
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: appLanguage.value == AppLanguage.bn ? 4 : 0),
        child: Row(
          children: [
            SizedBox(
              width: 58,
              child: mark == null
                  ? null
                  : Align(alignment: Alignment.centerLeft, child: FlagMark(mark, semantics: false)),
            ),
            Expanded(
              // A Bangla sentence ends in a short word such as নয়, which is
              // not to stand alone on a second line.
              child: appLanguage.value == AppLanguage.bn
                  ? Align(
                      alignment: Alignment.centerLeft,
                      child: BalancedText(text, style: style, textAlign: TextAlign.start),
                    )
                  : Text(text, style: style),
            ),
          ],
        ),
      ),
    );
  }
}
