import 'package:flutter/widgets.dart';

import '../../core/core.dart';
import '../theme/theme.dart';
import 'flag_mark.dart';

/// "The marks": what each mark means (design spec 7.10). Shown in the word
/// panel until five words are collected, and in a dialog from the rail and
/// Settings (`AppNav.showMarksKey`).
class MarksKey extends StatelessWidget {
  const MarksKey({super.key});

  static const List<(WordMark, String)> _rows = [
    (FlagMark.allKnown, 'Root, family and meaning known'),
    (
      WordMark(status: WordStatus.learning, rootApplicable: true, familyApplicable: true),
      'Learning, none known yet',
    ),
    (
      WordMark(status: WordStatus.learning, root: true, meaning: true, rootApplicable: true),
      'Family does not apply',
    ),
    (WordMark(status: WordStatus.remembered), 'Remembered'),
    (
      WordMark(rootApplicable: true, familiarRoot: true),
      'Not collected, but you have met its root',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('The marks, always root, family, meaning', style: AppType.label.on(c.t3)),
        const SizedBox(height: 4),
        for (final (mark, text) in _rows) _KeyRow(mark: mark, text: text),
        const _KeyRow(text: 'Hold a word to collect it'),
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
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: scaled(context, 28)),
      child: Row(
        children: [
          SizedBox(
            width: 58,
            child: mark == null
                ? null
                : Align(alignment: Alignment.centerLeft, child: FlagMark(mark, semantics: false)),
          ),
          Expanded(child: Text(text, style: AppType.action.weight(400).on(c.t2))),
        ],
      ),
    );
  }
}
