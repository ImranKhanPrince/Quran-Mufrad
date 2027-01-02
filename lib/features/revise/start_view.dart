import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../core/core.dart';
import '../../l10n/l10n.dart';
import '../../ui/shell/shell.dart';
import '../../ui/theme/theme.dart';
import '../../ui/widgets/widgets.dart';
import '../statistics/statistics_page.dart';
import 'revise_text.dart';
import 'session_plan.dart';

/// Revise before a session: what is waiting, how much of it to take, and
/// "Start", with the way to the statistics beside the title (design spec 9.2).
class StartView extends StatefulWidget {
  const StartView({super.key, required this.onStart});

  /// Starts a session of at most this many words.
  final ValueChanged<int> onStart;

  @override
  State<StartView> createState() => _StartViewState();
}

class _StartViewState extends State<StartView> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Words become due while the app is away.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    // Words become due with time alone, so look again when the tab comes back.
    TickerMode.valuesOf(context);
    final store = AppScope.of(context).store;
    return VisibleBuilder(
      listenable: Listenable.merge([store.changes, store.settings]),
      builder: (context, _) => StandingRoom(child: _build(context, store)),
    );
  }

  Widget _build(BuildContext context, UserStore store) {
    final compact = WindowClass.of(context).isCompact;
    final plan = SessionPlan.of(store);
    final title = Padding(
      padding: compact
          ? const EdgeInsets.fromLTRB(20, 12, 20, 0)
          : const EdgeInsets.fromLTRB(48, 20, 48, 0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        spacing: 16,
        children: [
          Flexible(
            child: Semantics(header: true, child: Text(l10n.common.revise, style: AppType.title)),
          ),
          // With no word collected there is nothing to count.
          if (store.collectedCount > 0)
            // Room in the row for the 44 a finger needs: a touch outside it
            // would be lost. The link is a line of 20 at the usual text size.
            Padding(
              padding: EdgeInsets.symmetric(
                vertical: math.max(0, (AppSpace.minTarget - scaled(context, 20)) / 2),
              ),
              child: TextLink(
                l10n.statistics.title,
                onTap: () =>
                    Navigator.of(context).push(instantRoute<void>((_) => const StatisticsPage())),
              ),
            ),
        ],
      ),
    );

    if (!plan.canPractise) {
      return SafeArea(
        child: Column(
          children: [
            title,
            Expanded(
              child: CentredScroll(
                padding: EdgeInsets.zero,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    EmptyState(
                      l10n.revise.collectToRevise,
                      action: l10n.common.openReader,
                      onAction: () => AppNav.of(context).go(AppTab.read),
                    ),
                    if (store.collectedCount == 0) const _ImportPointer(),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    final length = plan.lengthFrom(store.settings.value.sessionLength);
    final block = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (plan.preview.isNotEmpty) _WaitingWords(plan.preview),
        ReviseHeadline(plan.headline, explanation: plan.explanationFor(length)),
        if (plan.lengths.isNotEmpty) ...[
          const SizedBox(height: 24),
          // Three choices in large text can be wider than the narrowest phone;
          // then they are drawn smaller.
          FittedBox(
            fit: BoxFit.scaleDown,
            child: SegmentedControl<int>(
              segments: plan.lengths,
              value: length,
              minWidth: 220,
              onChanged: (n) =>
                  store.updateSettings((s) => s.copyWith(sessionLength: plan.remembered(n))),
            ),
          ),
        ],
      ],
    );
    final button = plan.due > 0
        ? AppButton.primary(l10n.revise.start, onTap: () => widget.onStart(length))
        : AppButton.primary(
            l10n.revise.practise,
            onTap: () => widget.onStart(SessionPlan.practiceLength),
          );

    if (compact) {
      return SafeArea(
        child: Column(
          children: [
            title,
            Expanded(
              child: CentredScroll(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: block,
              ),
            ),
            Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 20), child: button),
          ],
        ),
      );
    }
    return SafeArea(
      child: Column(
        children: [
          title,
          Expanded(
            child: CentredScroll(
              padding: const EdgeInsets.fromLTRB(48, 0, 48, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  block,
                  const SizedBox(height: 28),
                  SizedBox(width: 320, child: button),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The way back for someone who had words before a new install: one quiet
/// line, as under the empty Library.
class _ImportPointer extends StatelessWidget {
  const _ImportPointer();

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final question = l10n.common.usedBefore;
    final answer = l10n.common.importInSettings;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      child: Tappable.builder(
        onTap: () => AppNav.of(context).go(AppTab.settings),
        radius: 4,
        semanticLabel: '$question $answer',
        builder: (context, state) => Wrap(
          alignment: WrapAlignment.center,
          children: [
            Text('$question ', style: AppType.meta.on(c.t3)),
            Underlined(
              color: state.active ? c.t1 : c.outline,
              // Where the Bangla needs two lines they are of like length, and
              // the line under them is as wide as the longer one.
              child: BalancedText(answer, style: AppType.meta.on(c.t2)),
            ),
          ],
        ),
      ),
    );
  }
}

/// The words that wait, in Arabic only.
class _WaitingWords extends StatelessWidget {
  const _WaitingWords(this.words);

  final List<Lemma> words;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 26),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 320),
      child: Wrap(
        textDirection: TextDirection.rtl,
        alignment: WrapAlignment.center,
        spacing: 22,
        children: [
          for (final lemma in words)
            Padding(
              padding: const EdgeInsets.only(bottom: 6.3),
              child: ArabicWord(lemma.text, size: 29, color: AppColors.of(context).t2),
            ),
        ],
      ),
    ),
  );
}
