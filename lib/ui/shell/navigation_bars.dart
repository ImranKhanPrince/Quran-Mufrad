import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../theme/theme.dart';
import '../widgets/widgets.dart';
import 'app_nav.dart';
import 'breakpoints.dart';

(String, AppIconData) _face(AppTab tab) => switch (tab) {
  AppTab.read => ('Read', AppIcons.read),
  AppTab.revise => ('Revise', AppIcons.revise),
  AppTab.library => ('Library', AppIcons.library),
  AppTab.dictionary => ('Dictionary', AppIcons.dictionary),
  AppTab.settings => ('Settings', AppIcons.settings),
};

/// The system text size, or a little less where the longest label would not fit
/// in an item [width] wide. The same for all items, so they stay one size.
TextScaler _labelScaler(BuildContext context, double width) {
  final scaler = MediaQuery.textScalerOf(context);
  final style = AppType.nav.weight(600);
  final painter = TextPainter(textDirection: TextDirection.ltr, textScaler: scaler);
  var widest = 0.0;
  for (final tab in AppTab.values) {
    painter
      ..text = TextSpan(text: _face(tab).$1, style: style)
      ..layout();
    widest = math.max(widest, painter.width);
  }
  painter.dispose();
  final room = width - 2;
  if (widest <= room) return scaler;
  final size = style.fontSize!;
  return TextScaler.linear(scaler.scale(size) / size * room / widest);
}

/// The phone's navigation: 60 high plus the system inset, with a line on
/// top (design spec 7.3).
class BottomBar extends StatelessWidget {
  const BottomBar({super.key, required this.tab, required this.onTab});

  final AppTab tab;
  final ValueChanged<AppTab> onTab;

  static double heightOf(BuildContext context) =>
      1 + scaled(context, 60) + MediaQuery.viewPaddingOf(context).bottom;

  @override
  Widget build(BuildContext context) {
    final scaler = _labelScaler(context, MediaQuery.sizeOf(context).width / AppTab.values.length);
    return ColoredBox(
      color: AppColors.of(context).bg,
      child: SizedBox(
        height: heightOf(context),
        child: Column(
          children: [
            const Hairline(),
            SizedBox(
              height: scaled(context, 60),
              child: Row(
                children: [
                  for (final t in AppTab.values)
                    Expanded(
                      child: _NavItem(
                        tab: t,
                        active: t == tab,
                        line: _ActiveLine.top,
                        labelScaler: scaler,
                        onTap: () => onTab(t),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The navigation from 600 wide: 72 wide, the app's mark on top (opens "The
/// marks"), Settings at the bottom (design spec 7.3).
class NavRail extends StatelessWidget {
  const NavRail({super.key, required this.tab, required this.onTab, required this.onMark});

  final AppTab tab;
  final ValueChanged<AppTab> onTab;
  final VoidCallback onMark;

  @override
  Widget build(BuildContext context) {
    final itemHeight = scaled(context, 64);
    final scaler = _labelScaler(context, WindowClass.railWidth - 1);
    Widget item(AppTab t) => SizedBox(
      height: itemHeight,
      child: _NavItem(
        tab: t,
        active: t == tab,
        line: _ActiveLine.left,
        labelScaler: scaler,
        onTap: () => onTab(t),
      ),
    );
    return ColoredBox(
      color: AppColors.of(context).bg,
      child: SafeArea(
        right: false,
        child: SizedBox(
          width: WindowClass.railWidth,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                // Scrolls only in windows too low for all five.
                child: CustomScrollView(
                  primary: false,
                  slivers: [
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Column(
                        children: [
                          SizedBox(
                            height: 56,
                            width: double.infinity,
                            child: Tappable(
                              onTap: onMark,
                              semanticLabel: 'The marks',
                              outset: const EdgeInsets.fromLTRB(-6, -6, -5, -6),
                              focusOffset: 0,
                              child: const Center(
                                child: FlagMark(FlagMark.allKnown, semantics: false),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          item(AppTab.read),
                          item(AppTab.revise),
                          item(AppTab.library),
                          item(AppTab.dictionary),
                          const Spacer(),
                          item(AppTab.settings),
                          const SizedBox(height: 10),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const Hairline.vertical(),
            ],
          ),
        ),
      ),
    );
  }
}

/// The edge the active item's line sits on.
enum _ActiveLine { top, left }

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.tab,
    required this.active,
    required this.line,
    required this.labelScaler,
    required this.onTap,
  });

  final AppTab tab;
  final bool active;
  final _ActiveLine line;
  final TextScaler labelScaler;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final (label, icon) = _face(tab);
    final color = active ? c.t1 : c.t3;
    final top = line == _ActiveLine.top;
    return Tappable(
      onTap: onTap,
      // The active line, not a fill, says which one is on.
      inGroup: true,
      semanticLabel: label,
      outset: top
          ? const EdgeInsets.fromLTRB(-12, -4, -12, -4)
          : const EdgeInsets.fromLTRB(-6, -3, -5, -3),
      focusOffset: 0,
      showSelectedFill: false,
      selected: active,
      child: Stack(
        fit: StackFit.expand,
        clipBehavior: Clip.none,
        children: [
          if (active)
            Positioned(
              // On the phone the line lies over the divider.
              top: top ? -1 : 0,
              bottom: top ? null : 0,
              left: 0,
              right: top ? 0 : null,
              child: Center(
                child: SizedBox(
                  width: top ? 28 : 2,
                  height: top ? 2 : 28,
                  child: ColoredBox(color: c.gold),
                ),
              ),
            ),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AppIcon(icon, color: color),
              const SizedBox(height: 5),
              Text(
                label,
                softWrap: false,
                textScaler: labelScaler,
                style: AppType.nav.weight(active ? 600 : 500).on(color),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
