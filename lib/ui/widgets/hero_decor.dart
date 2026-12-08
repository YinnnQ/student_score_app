import 'package:flutter/material.dart';

import '../../core/app_palette.dart';

/// 首页 hero 与设置页资料卡共用的背景装饰。
///
/// 四个图形的位置、尺寸、透明度都在这里定义一次，两个页面都复用它，
/// 避免"各写各的导致图形位置对不上"。使用方式：
///
/// ```dart
/// Stack(
///   children: [
///     Positioned.fill(child: HeroDecor()),
///     ...内容...
///   ],
/// )
/// ```
class HeroDecor extends StatelessWidget {
  const HeroDecor({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = context.palette;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    Widget ring(double size, Color color, double stroke) => Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: color, width: stroke),
      ),
    );

    Widget glow(double size, Color color) => Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, color: color),
    );

    return Stack(
      children: [
        // ① 右上：细描边大圆
        Positioned(
          right: -100,
          top: -150,
          child: ring(
            360,
            isDark
                ? Colors.white.withValues(alpha: 0.075)
                : scheme.primary.withValues(alpha: 0.14),
            1.2,
          ),
        ),
        // ② 右上：实心柔光
        Positioned(
          right: -30,
          top: -70,
          child: glow(
            230,
            isDark
                ? Colors.white.withValues(alpha: 0.035)
                : scheme.primary.withValues(alpha: 0.075),
          ),
        ),
        // ③ 左下：品牌光晕
        Positioned(
          left: -90,
          bottom: -170,
          child: glow(330, palette.heroGlow.withValues(alpha: 0.10)),
        ),
        // ④ 右下：细描边圆
        Positioned(
          right: 80,
          bottom: -130,
          child: ring(
            260,
            isDark
                ? Colors.white.withValues(alpha: 0.05)
                : scheme.secondary.withValues(alpha: 0.10),
            1,
          ),
        ),
      ],
    );
  }
}
