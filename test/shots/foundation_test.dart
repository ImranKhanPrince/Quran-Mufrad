import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/app.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/features/reader/reader_screen.dart';
import 'package:mufradat/ui/shell/launch.dart';
import 'package:mufradat/ui/shell/shell.dart';
import 'package:mufradat/ui/theme/theme.dart';
import 'package:mufradat/ui/widgets/widgets.dart';

import '../support/shots.dart';

/// Every shared component in every state, and the shell at every size.
void main() {
  for (final brightness in Brightness.values) {
    final dark = brightness == Brightness.dark;
    final suffix = dark ? '-dark' : '';

    shotTest('component gallery ${brightness.name}', (tester) async {
      final env = await ShotEnv.load(tester);
      await pumpShot(
        tester,
        AppFrame(repo: env.repo, store: env.store, brightness: brightness, child: const _Gallery()),
        ShotSize.desktop,
      );
      UndoBar.show(tester.element(find.byType(_Gallery)), 'Collected يُوقِنُونَ', onUndo: () {});
      FocusManager.instance.highlightStrategy = FocusHighlightStrategy.alwaysTraditional;
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: tester.getCenter(find.text('Hovered row')));
      _focused.requestFocus();
      await settle(tester);
      await snap(tester, 'foundation-gallery$suffix');
      await mouse.removePointer();
      FocusManager.instance.highlightStrategy = FocusHighlightStrategy.automatic;
      await _endUndo(tester);
    });

    shotTest('type and Arabic ${brightness.name}', (tester) async {
      final env = await ShotEnv.load(tester);
      await pumpShot(
        tester,
        AppFrame(
          repo: env.repo,
          store: env.store,
          brightness: brightness,
          child: const _TypeSheet(),
        ),
        ShotSize.desktop,
      );
      await snap(tester, 'foundation-type$suffix');
    });

    for (final size in ShotSize.values) {
      shotTest('shell ${size.name} ${brightness.name}', (tester) async {
        final env = await ShotEnv.load(tester);
        env.store.updateSettings((s) => s.copyWith(theme: dark ? AppTheme.dark : AppTheme.light));
        if (size == ShotSize.phone) _phoneInsets(tester, size);
        await pumpShot(tester, MufradatApp(repo: env.repo, store: env.store), size);
        await snap(tester, 'foundation-shell-${size.name}$suffix');
      });
    }

    shotTest('marks key and dialog ${brightness.name}', (tester) async {
      final env = await ShotEnv.load(tester);
      env.store.updateSettings((s) => s.copyWith(theme: dark ? AppTheme.dark : AppTheme.light));
      _phoneInsets(tester, ShotSize.phone);
      await pumpShot(tester, MufradatApp(repo: env.repo, store: env.store), ShotSize.phone);
      final context = tester.element(find.byType(ReaderScreen));
      AppNav.of(context).showMarksKey();
      await settle(tester);
      await snap(tester, 'foundation-marks-key$suffix');
      await tester.tap(find.text('OK'));
      await settle(tester);
      UndoBar.show(tester.element(find.byType(Navigator).last), 'Marked remembered', onUndo: () {});
      showAppDialog(
        context,
        title: 'Replace all your words?',
        text: 'The 14 words on this phone will be deleted.',
        cancel: 'Cancel',
        confirm: 'Replace',
        link: 'Merge instead',
        danger: true,
      );
      await settle(tester);
      await snap(tester, 'foundation-dialog$suffix');
      await _endUndo(tester);
    });
  }

  for (final (name, window) in const [
    ('phone', Size(390, 844)),
    ('phone-narrow', Size(320, 700)),
    ('tablet', Size(834, 1194)),
  ]) {
    shotTest('dictionary tab with large text, $name', (tester) async {
      final env = await ShotEnv.load(tester);
      final size = name == 'tablet' ? ShotSize.tablet : ShotSize.phone;
      if (size == ShotSize.phone) _phoneInsets(tester, size);
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpShot(tester, MufradatApp(repo: env.repo, store: env.store), size);
      tester.view.physicalSize = window * size.pixelRatio;
      await settle(tester);
      await tester.tap(find.text('Dictionary'));
      await settle(tester);
      await snap(tester, 'foundation-nav-large-text-$name');
    });
  }

  shotTest('controls on a phone with the largest text', (tester) async {
    final env = await ShotEnv.load(tester);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    _phoneInsets(tester, ShotSize.phone);
    await pumpShot(
      tester,
      AppFrame(
        repo: env.repo,
        store: env.store,
        child: const SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, 40, 20, 100),
          child: _Controls(),
        ),
      ),
      ShotSize.phone,
    );
    UndoBar.show(tester.element(find.byType(_Controls)), 'Collected يُوقِنُونَ', onUndo: () {});
    await settle(tester);
    await snap(tester, 'foundation-large-text');
    await _endUndo(tester);
  });

  shotTest('launch states', (tester) async {
    await ShotEnv.load(tester);
    await pumpShot(
      tester,
      Launch<int>(
        load: () => Future.delayed(const Duration(minutes: 1), () => 1),
        builder: (_) => const SizedBox(),
      ),
      ShotSize.phone,
    );
    await snap(tester, 'foundation-launch');
    await tester.pump(const Duration(minutes: 2));
    await pumpShot(
      tester,
      Launch<int>(
        key: UniqueKey(),
        load: () async => throw Exception('missing asset'),
        builder: (_) => const SizedBox(),
      ),
      ShotSize.phone,
    );
    await snap(tester, 'foundation-launch-failed');
  });
}

final _focused = FocusNode();

Future<void> _endUndo(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 7));
  await tester.pump(const Duration(seconds: 1));
}

/// The status bar and gesture area of the phone mockups.
void _phoneInsets(WidgetTester tester, ShotSize size) {
  final insets = FakeViewPadding(top: 32 * size.pixelRatio, bottom: 20 * size.pixelRatio);
  tester.view.padding = insets;
  tester.view.viewPadding = insets;
}

WordMark _mark(WordStatus status, bool root, bool? family, bool meaning) => WordMark(
  status: status,
  root: root,
  family: family ?? false,
  meaning: meaning,
  rootApplicable: true,
  familyApplicable: family != null,
);

class _Gallery extends StatelessWidget {
  const _Gallery();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.all(32),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 40,
      children: [
        Expanded(child: _Controls()),
        Expanded(child: _Marks()),
        Expanded(child: _Areas()),
      ],
    ),
  );
}

class _Controls extends StatefulWidget {
  const _Controls();
  @override
  State<_Controls> createState() => _ControlsState();
}

class _ControlsState extends State<_Controls> {
  double _size = 1;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 14,
    children: [
      AppButton.primary('Start', onTap: () {}, keyCap: 'Space'),
      Row(
        spacing: 10,
        children: [
          Expanded(
            child: AppButton.quiet('Collected', icon: AppIcons.check, onTap: () {}),
          ),
          Expanded(child: AppButton.outlined('Mark remembered', onTap: () {})),
        ],
      ),
      Row(
        spacing: 10,
        children: [
          Expanded(
            child: AppButton.outlined('Next', keyCap: 'R', onTap: () {}),
          ),
          Expanded(child: AppButton.quiet('Remove', danger: true, onTap: () {})),
        ],
      ),
      TextLink('Reveal all', onTap: () {}),
      Wrap(
        spacing: 7,
        runSpacing: 8,
        children: [
          AppChip('All', count: 14, selected: true, singleChoice: true, onTap: () {}),
          AppChip('Learning', count: 9, singleChoice: true, onTap: () {}),
          AppChip('Remembered', count: 5, singleChoice: true, onTap: () {}),
        ],
      ),
      Wrap(
        spacing: 7,
        runSpacing: 8,
        children: [
          AppChip('Root', count: 2, dash: true, onTap: () {}),
          AppChip('Family', count: 4, dash: true, selected: true, onTap: () {}),
        ],
      ),
      SegmentedControl<int>(
        segments: const {0: 'System', 1: 'Light', 2: 'Dark'},
        value: 0,
        onChanged: (_) {},
      ),
      SegmentedControl<int>(
        segments: const {0: '5 words', 1: 'All 9'},
        value: 0,
        minWidth: 220,
        onChanged: (_) {},
      ),
      const SearchField(hint: 'Arabic, meaning or root'),
      Row(
        spacing: 16,
        children: [
          AppSwitch(value: true, onChanged: (_) {}),
          AppSwitch(value: false, onChanged: (_) {}),
        ],
      ),
      Row(
        spacing: 14,
        children: [
          Text('Arabic size', style: AppType.body),
          Expanded(
            child: AppSlider(
              value: _size,
              min: 0.8,
              max: 1.6,
              step: 0.05,
              semanticLabel: 'Arabic size',
              format: (v) => '${(v * 100).round()}%',
              onChanged: (v) => setState(() => _size = v),
            ),
          ),
          Text('${(_size * 100).round()}%', style: AppType.action.weight(400)),
        ],
      ),
      Row(
        spacing: 8,
        children: [
          Expanded(child: Veil(onTap: () {}, metBefore: true)),
          Expanded(child: Veil(onTap: () {})),
        ],
      ),
    ],
  );
}

class _Marks extends StatelessWidget {
  const _Marks();

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final marks = [
      FlagMark.allKnown,
      _mark(WordStatus.learning, true, true, false),
      _mark(WordStatus.learning, false, false, false),
      _mark(WordStatus.learning, true, null, true),
      _mark(WordStatus.remembered, true, true, true),
      const WordMark(rootApplicable: true, familyApplicable: true, familiarRoot: true),
      const WordMark(status: WordStatus.learning, meaning: true),
      WordMark.empty,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 14,
      children: [
        for (final m in marks)
          Row(
            spacing: 20,
            children: [
              FlagMark(m),
              FlagMark(m, size: MarkSize.lg),
              FlagMark(m, listRow: true),
              for (final f in Flag.values) SingleFlagMark(m, f),
            ],
          ),
        ColoredBox(
          color: c.sunken2,
          child: Padding(padding: const EdgeInsets.all(8), child: FlagMark(marks[1])),
        ),
        for (final on in [true, false])
          Row(
            spacing: 16,
            children: [for (final f in Flag.values) Expanded(child: FootFlagMark(f, on: on))],
          ),
        const MarksKey(),
        const Hairline(),
        Wrap(
          spacing: 14,
          runSpacing: 10,
          children: [
            for (final i in AppIcons.values) AppIcon(i),
            for (final i in AppIcons.values) AppIcon(i, size: 32, color: c.t3),
          ],
        ),
        const Hairline(),
        const ArabicText('أ م ن', size: 25),
      ],
    );
  }
}

class _Areas extends StatelessWidget {
  const _Areas();

  Widget _row(String text, {bool selected = false, FocusNode? focus}) => Tappable(
    onTap: () {},
    selected: selected,
    focusNode: focus,
    outset: const EdgeInsets.symmetric(horizontal: 12),
    child: SizedBox(
      height: 48,
      width: double.infinity,
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(text, style: AppType.rowTitle),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 10,
    children: [
      _row('Plain row'),
      _row('Selected row', selected: true),
      _row('Hovered row'),
      _row('Focused row', focus: _focused),
      AppDialog(
        title: 'Remove this word?',
        content: Text(
          'Its flags and your note on how it morphed will be deleted. The root note stays.',
          style: AppType.body.weight(400).on(AppColors.of(context).t2),
        ),
        actions: [
          AppButton.outlined('Keep', height: 46, onTap: () {}),
          AppButton.quiet('Remove', height: 46, danger: true, onTap: () {}),
        ],
      ),
      SizedBox(
        height: 160,
        child: EmptyState(
          'Words you collect while reading appear here.',
          action: 'Open the reader',
          onAction: () {},
        ),
      ),
    ],
  );
}

class _TypeSheet extends StatelessWidget {
  const _TypeSheet();

  @override
  Widget build(BuildContext context) {
    final styles = {
      'title': AppType.title, 'headline': AppType.headline, 'rootNote': AppType.rootNote, //
      'numeral': AppType.numeral, 'answer': AppType.answer, 'meaning': AppType.meaning,
      'translit': AppType.translit, 'rowTitle': AppType.rowTitle,
      'translation': AppType.translation, 'note': AppType.note, 'label': AppType.label,
      'bar': AppType.bar, 'barAction': AppType.barAction, 'button': AppType.button,
      'body': AppType.body, 'action': AppType.action, 'sys': AppType.sys, 'meta': AppType.meta,
      'gloss': AppType.gloss, 'nav': AppType.nav,
    };
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 10,
              children: [
                for (final e in styles.entries)
                  Text('${e.key}: yu\'minūna ʿayn ḍḥṣṭẓ 879× · I IV', style: e.value),
              ],
            ),
          ),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                ArabicText('يُؤْمِنُونَ', size: 44),
                ArabicText('عَظِيمٌۭ', size: 36),
                ArabicText('آمَنَ', size: 32),
                ArabicText('مُتَّقي', size: 26),
                ArabicText('أ م ن', size: 25),
                ArabicText('أَفْعَلَ', size: 22),
                ArabicText('أ م ن', size: 17),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
