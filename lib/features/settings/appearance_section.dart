import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/widgets.dart';

import '../../core/core.dart';
import '../../l10n/l10n.dart';
import '../../ui/ayah/ayah.dart';
import '../../ui/shell/shell.dart';
import '../../ui/theme/theme.dart';
import '../../ui/widgets/widgets.dart';
import 'settings_parts.dart';

/// Theme, Arabic font and Arabic size, with a line of Quran text as chosen.
class AppearanceSection extends StatelessWidget {
  const AppearanceSection({super.key});

  @override
  Widget build(BuildContext context) {
    final store = AppScope.of(context).store;
    return ValueListenableBuilder(
      valueListenable: store.settings,
      builder: (context, settings, _) => SettingsSection(
        label: l10n.settings.appearance,
        children: [
          _ChoiceRow(
            label: l10n.settings.theme,
            segments: {
              AppTheme.system: l10n.settings.themeSystem(onWeb: kIsWeb),
              AppTheme.light: l10n.settings.themeLight,
              AppTheme.dark: l10n.settings.themeDark,
            },
            value: settings.theme,
            onChanged: (theme) => store.updateSettings((s) => s.copyWith(theme: theme)),
          ),
          const _ArabicFontRow(),
          _ArabicSizeRow(
            value: settings.arabicScale,
            onChanged: (scale) => store.updateSettings((s) => s.copyWith(arabicScale: scale)),
          ),
          const SizedBox(height: AppSpace.s8),
          _Sample(size: AyahMetrics.readerOf(context, settings).q),
        ],
      ),
    );
  }
}

/// A label with its choices beside it, one of which is on.
class _ChoiceRow<T> extends StatelessWidget {
  const _ChoiceRow({
    required this.label,
    required this.segments,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final Map<T, String> segments;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(minHeight: scaled(context, 48)),
    // The control moves under its label where large text leaves no room.
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpace.s16,
      runSpacing: AppSpace.s4,
      children: [
        SettingsText(label),
        // On the narrowest phones with the largest text the three themes are
        // wider than the page in Bangla.
        FittedBox(
          fit: BoxFit.scaleDown,
          child: SegmentedControl<T>(segments: segments, value: value, onChanged: onChanged),
        ),
      ],
    ),
  );
}

/// "Arabic font". The choice loads while the old font stays on screen. If it
/// cannot be loaded, [AppData] puts the setting back, and a line here says so
/// until a font has been changed.
class _ArabicFontRow extends StatefulWidget {
  const _ArabicFontRow();

  @override
  State<_ArabicFontRow> createState() => _ArabicFontRowState();
}

class _ArabicFontRowState extends State<_ArabicFontRow> {
  UserStore? _store;

  /// The font on screen.
  late ArabicFont _shown;

  /// The setting as this row last saw it.
  late ArabicFont _chosen;

  /// [_chosen] is on its way to the screen.
  bool _loading = false;
  bool _failed = false;

  /// How often a font could not be loaded, so that each time is announced.
  int _failures = 0;

  /// The change of the setting comes from this row.
  bool _choosing = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final AppScope(:store, :script) = AppScope.of(context);
    _shown = script.font;
    if (store != _store) {
      _store?.settings.removeListener(_onSettings);
      _store = store..settings.addListener(_onSettings);
      _chosen = store.settings.value.arabicFont;
      _loading = false;
      // The chosen font could not be opened when the app started.
      _failed = _chosen != _shown;
    }
    if (_chosen == _shown) _loading = _failed = false;
  }

  @override
  void dispose() {
    _store?.settings.removeListener(_onSettings);
    super.dispose();
  }

  void _onSettings() {
    final font = _store!.settings.value.arabicFont;
    if (_choosing || font == _chosen) return;
    setState(() {
      _chosen = font;
      // Back to what is on screen without a tap: it could not be loaded.
      if (font == _shown && _loading) {
        _failed = true;
        _failures++;
      }
      _loading = font != _shown;
    });
  }

  void _choose(ArabicFont font) {
    void set(ArabicFont font) => _store!.updateSettings((s) => s.copyWith(arabicFont: font));
    setState(() {
      _chosen = font;
      _loading = font != _shown;
      if (!_loading) _failed = false;
    });
    _choosing = true;
    // After a failed start the setting still names the font that is missing.
    // Only a change makes [AppData] try again.
    if (_store!.settings.value.arabicFont == font) set(_shown);
    set(font);
    _choosing = false;
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _ChoiceRow(
        label: l10n.settings.arabicFont,
        segments: {
          ArabicFont.madinah: l10n.settings.madinah,
          ArabicFont.amiri: l10n.settings.amiri,
        },
        value: _loading ? _chosen : _shown,
        onChanged: _choose,
      ),
      if (_failed)
        Padding(
          key: ValueKey(_failures),
          padding: const EdgeInsets.only(top: AppSpace.s4, bottom: AppSpace.s8),
          child: Semantics(
            liveRegion: true,
            child: Text(
              l10n.settings.fontNotLoaded,
              style: AppType.meta.on(AppColors.of(context).t2),
            ),
          ),
        ),
    ],
  );
}

class _ArabicSizeRow extends StatelessWidget {
  const _ArabicSizeRow({required this.value, required this.onChanged});

  final double value;
  final ValueChanged<double> onChanged;

  static String _percent(double v) => l10n.common.percent((v * 100).round());

  @override
  Widget build(BuildContext context) => SizedBox(
    height: scaled(context, 48),
    child: Row(
      children: [
        // The slider says both to screen readers.
        ExcludeSemantics(child: SettingsText(l10n.settings.arabicSize)),
        const SizedBox(width: 14),
        Expanded(
          child: AppSlider(
            value: value,
            min: 0.8,
            max: 1.6,
            step: 0.05,
            semanticLabel: l10n.settings.arabicSize,
            format: _percent,
            onChanged: onChanged,
          ),
        ),
        const SizedBox(width: 14),
        // As wide as the longest value, so the track does not change length.
        ExcludeSemantics(
          child: Stack(
            alignment: Alignment.centerRight,
            children: [
              Visibility(
                visible: false,
                maintainSize: true,
                maintainAnimation: true,
                maintainState: true,
                child: Text(_percent(1), style: AppType.body.weight(400)),
              ),
              Text(_percent(value), style: AppType.body.weight(400).on(AppColors.of(context).t2)),
            ],
          ),
        ),
      ],
    ),
  );
}

/// The start of 2:2, at the reader's size and in the font on screen.
class _Sample extends StatelessWidget {
  const _Sample({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final script = AppScope.of(context).script;
    final words = [for (final word in sampleWords) script.plainTextOf(word)];
    return Container(
      constraints: BoxConstraints(
        minHeight: math.max(76, size * AppType.arabicHeight + AppSpace.s16),
      ),
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s8),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: c.sunken,
        borderRadius: BorderRadius.circular(AppRadius.control),
      ),
      // Wraps rather than shrinking, so the size shown is the size chosen.
      child: Text.rich(
        TextSpan(
          style: words.first.style(size, c.t1),
          children: [
            for (final (i, word) in words.indexed) ...[
              if (i > 0) const TextSpan(text: ' '),
              word.span(size, c.t1),
            ],
          ],
        ),
        strutStyle: words.first.strut(size),
        textDirection: TextDirection.rtl,
        textAlign: TextAlign.center,
        textScaler: TextScaler.noScaling,
      ),
    );
  }
}

/// The first four words of 2:2. They are here because the surah may not be in
/// memory; a script needs only their place and text.
@visibleForTesting
final sampleWords = [
  _word(1, '\u0630\u064E\u0670\u0644\u0650\u0643\u064E'), // ذَٰلِكَ
  _word(2, '\u0671\u0644\u0652\u0643\u0650\u062A\u064E\u0640\u0670\u0628\u064F'), // ٱلْكِتَـٰبُ
  _word(3, '\u0644\u064E\u0627'), // لَا
  _word(4, '\u0631\u064E\u064A\u0652\u0628\u064E'), // رَيْبَ
];

Word _word(int number, String text) => Word(
  loc: WordLoc(2, 2, number),
  text: text,
  gloss: '',
  translit: '',
  lemmaId: -1,
  mainSegment: 0,
  segments: const [],
);
