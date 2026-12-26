import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../core/core.dart';
import '../../ui/ayah/ayah.dart';
import '../../ui/shell/shell.dart';
import '../../ui/theme/theme.dart';
import '../../ui/widgets/widgets.dart';
import 'settings_parts.dart';

/// Theme and Arabic size, with a line of Quran text at the chosen size.
class AppearanceSection extends StatelessWidget {
  const AppearanceSection({super.key});

  @override
  Widget build(BuildContext context) {
    final store = AppScope.of(context).store;
    return ValueListenableBuilder(
      valueListenable: store.settings,
      builder: (context, settings, _) => SettingsSection(
        label: 'Appearance',
        children: [
          _ThemeRow(
            value: settings.theme,
            onChanged: (theme) => store.updateSettings((s) => s.copyWith(theme: theme)),
          ),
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

class _ThemeRow extends StatelessWidget {
  const _ThemeRow({required this.value, required this.onChanged});

  final AppTheme value;
  final ValueChanged<AppTheme> onChanged;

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
        const SettingsText('Theme'),
        SegmentedControl<AppTheme>(
          segments: const {
            AppTheme.system: 'System',
            AppTheme.light: 'Light',
            AppTheme.dark: 'Dark',
          },
          value: value,
          onChanged: onChanged,
        ),
      ],
    ),
  );
}

class _ArabicSizeRow extends StatelessWidget {
  const _ArabicSizeRow({required this.value, required this.onChanged});

  final double value;
  final ValueChanged<double> onChanged;

  static String _percent(double v) => '${(v * 100).round()}%';

  @override
  Widget build(BuildContext context) => SizedBox(
    height: scaled(context, 48),
    child: Row(
      children: [
        // The slider says both to screen readers.
        const ExcludeSemantics(child: SettingsText('Arabic size')),
        const SizedBox(width: 14),
        Expanded(
          child: AppSlider(
            value: value,
            min: 0.8,
            max: 1.6,
            step: 0.05,
            semanticLabel: 'Arabic size',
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

/// The start of 2:2, at the reader's size.
class _Sample extends StatelessWidget {
  const _Sample({required this.size});

  static const String _text = 'ذَٰلِكَ ٱلْكِتَـٰبُ لَا رَيْبَ';

  final double size;

  @override
  Widget build(BuildContext context) => Container(
    constraints: BoxConstraints(
      minHeight: math.max(76, size * AppType.arabicHeight + AppSpace.s16),
    ),
    padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s8),
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: AppColors.of(context).sunken,
      borderRadius: BorderRadius.circular(AppRadius.control),
    ),
    // Wraps rather than shrinking, so the size shown is the size chosen.
    child: Text(
      _text,
      style: AppType.arabic(size, AppColors.of(context).t1),
      textDirection: TextDirection.rtl,
      textAlign: TextAlign.center,
      textScaler: TextScaler.noScaling,
    ),
  );
}
