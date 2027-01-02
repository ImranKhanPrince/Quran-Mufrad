import 'package:flutter/widgets.dart';

import '../../core/core.dart';
import '../../l10n/l10n.dart';
import '../../ui/theme/theme.dart';
import '../../ui/widgets/widgets.dart';
import 'panel_metrics.dart';
import 'word_sections.dart';

/// "Your revision": how far a collected word has come, when it comes back,
/// how often all of it was known, and the last answers (revise spec 2.6).
///
/// It gives no answer away, so it shows while the user is guessing too. It is
/// nothing for a word that is not collected.
class WordRevision extends StatelessWidget {
  const WordRevision({super.key, required this.store, required this.lemma});

  /// Between the last answers, and before their label.
  static const double _marksApart = 12;

  final UserStore store;
  final Lemma lemma;

  @override
  Widget build(BuildContext context) {
    final entry = store.entryOf(lemma);
    if (entry == null) return const SizedBox.shrink();
    final c = AppColors.of(context);
    final metrics = PanelMetrics.of(context);
    final sched = entry.sched;
    final learning = entry.status == WordStatus.learning;
    final stage = stageOf(entry);
    final answers = store.lastAnswers(lemma);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Hairline(),
        Padding(
          padding: EdgeInsets.only(top: metrics.sectionTop, bottom: metrics.sectionBottom),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Expanded(child: SectionLabel(l10n.word.yourRevision)),
                  if (learning) ...[
                    const SizedBox(width: 12),
                    Semantics(
                      label: l10n.word.stageSpoken(stage, sched.box),
                      child: ExcludeSemantics(
                        child: Text(l10n.common.stage(stage), style: AppType.body.on(c.t1)),
                      ),
                    ),
                  ],
                ],
              ),
              if (learning) ...[
                const SizedBox(height: 10),
                StepLine(step: sched.box),
                const SizedBox(height: 10),
                Text(
                  returnLine(entry, store.now.millisecondsSinceEpoch),
                  style: AppType.meta.on(c.t2),
                ),
              ] else ...[
                const SizedBox(height: 6),
                Text(l10n.word.notAsked, style: AppType.meta.on(c.t2)),
              ],
              if (sched.reviews > 0) ...[
                const SizedBox(height: 2),
                Text(
                  l10n.word.allKnown(sched.reviews - sched.lapses, sched.reviews),
                  style: AppType.meta.on(c.t3),
                ),
              ],
              if (answers.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: _marksApart,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    for (final answer in answers) _PastMark(answer: answer, lemma: lemma),
                    Text(l10n.word.lastAnswers, style: AppType.meta.on(c.t3)),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// One of the last answers: a mark of what was known then, heard with its day.
class _PastMark extends StatelessWidget {
  const _PastMark({required this.answer, required this.lemma});

  final PastAnswer answer;
  final Lemma lemma;

  @override
  Widget build(BuildContext context) {
    final mark = WordMark(
      status: WordStatus.learning,
      root: answer.root,
      family: answer.family,
      meaning: answer.meaning,
      rootApplicable: lemma.hasRoot,
      familyApplicable: lemma.hasFamily,
    );
    return Semantics(
      container: true,
      label: l10n.word.answerSpoken(answer.at, describeMark(mark)),
      child: FlagMark(mark, semantics: false),
    );
  }
}

/// When the learning word [entry] comes back, and how long it waits after it
/// is known then: "Comes back in 5 days. Know all of it then, and it waits 14
/// days."
String returnLine(WordEntry entry, int nowMs) {
  final sched = entry.sched;
  final days = daysAfterKnown(sched);
  return sched.due <= nowMs
      ? l10n.word.readyWaits(days)
      : l10n.word.backWaits(sched.waitLabel(nowMs), days);
}

/// The short form of [returnLine], for the head of the panel: "Ready to
/// revise", "Comes back in 5 days". Null for a word that is not learning.
String? returnHead(WordEntry? entry, int nowMs) {
  if (entry == null || entry.status != WordStatus.learning) return null;
  final sched = entry.sched;
  return sched.due <= nowMs ? l10n.word.ready : l10n.revise.comesBack(sched.waitLabel(nowMs));
}
