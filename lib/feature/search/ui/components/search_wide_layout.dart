import 'dart:math' as math;

import 'package:bilimusic/common/components/glass_panel.dart';
import 'package:bilimusic/core/theme/app_design.dart';
import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

/// 从这一可用宽度起搜索页分两栏：侧栏上限 360 正好是 900 的 2/5。
const double searchWideBreakpoint = 900;

const double searchSidePanelMaxWidth = 360;

class SearchWideLayout extends StatelessWidget {
  const SearchWideLayout({super.key, required this.main, required this.side});

  final Widget main;
  final Widget side;

  static const double _columnGap = AppSpacing.xl;
  static const double _sideInset = AppSpacing.lg;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double sideWidth = math.min(
          constraints.maxWidth * 2 / 5,
          searchSidePanelMaxWidth,
        );
        final double mainWidth = math.max(
          0,
          constraints.maxWidth - sideWidth - _columnGap - _sideInset,
        );

        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SizedBox(width: mainWidth, child: main),
            const SizedBox(width: _columnGap),
            Padding(
              padding: const EdgeInsets.only(
                top: AppSpacing.md,
                right: _sideInset,
              ),
              child: SizedBox(width: sideWidth, child: side),
            ),
          ],
        );
      },
    );
  }
}

/// 宽屏搜索页侧栏用的磨砂玻璃面板。
class SearchGlassPanel extends StatelessWidget {
  const SearchGlassPanel({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;

    return GlassPanel(
      settings: appFrostGlassSettings(context),
      shape: LiquidRoundedSuperellipse(
        borderRadius: AppRadius.xl,
        side: BorderSide(
          color: colorScheme.outline.withValues(alpha: 0.2),
          width: 0.8,
        ),
      ),
      padding: padding,
      child: Material(type: MaterialType.transparency, child: child),
    );
  }
}
