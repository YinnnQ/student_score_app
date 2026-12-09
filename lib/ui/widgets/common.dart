import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../models/analysis.dart';

/// 统一的数字格式化：保留 [digits] 位小数。
String fmt(double value, [int digits = 1]) => value.toStringAsFixed(digits);

/// 百分比格式化。
String fmtPercent(double value) => '${value.toStringAsFixed(1)}%';

/// 分数段统一配色：不及格 / 及格 / 中等 / 良好 / 优秀。
///
/// 分数段会随及格线动态变化，因此统一按 [ScoreBandKind] 取色，
/// 避免页面里按旧字符串键（如 `60-69`）硬编码导致图例错位。
/// 传入 [AppPalette] 时，不及格 / 及格 / 优秀会跟随主题提亮，保证深色模式可读。
Color scoreBandColor(ScoreBandKind kind, {AppPalette? palette}) {
  switch (kind) {
    case ScoreBandKind.fail:
      return palette?.danger ?? const Color(0xFFD1435B);
    case ScoreBandKind.pass:
      return palette?.gold ?? const Color(0xFFE5A12E);
    case ScoreBandKind.medium:
      return const Color(0xFF7C5CE5);
    case ScoreBandKind.good:
      return const Color(0xFF2F6FED);
    case ScoreBandKind.excellent:
      return palette?.success ?? const Color(0xFF12A576);
  }
}

/// 品牌标识：学士帽 + 上升柱状图。
///
/// 语义上「学士帽＝学生、上升柱＝成绩」，几何上只用直线与圆角矩形，
/// 在 24dp～512dp 的各尺寸下都能保持清晰；同一套几何同时用于生成
/// Windows / Android / Web 的应用图标，保证三端品牌完全一致。
class AppBrandMark extends StatelessWidget {
  const AppBrandMark({super.key, this.size = 40, this.radius});

  final double size;
  final double? radius;

  @override
  Widget build(BuildContext context) {
    final r = radius ?? size * 0.28;
    final ring = size * 0.02 < 0.8 ? 0.8 : size * 0.02;
    final scheme = Theme.of(context).colorScheme;
    final palette = context.palette;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: palette.brandGradient,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(r),
        boxShadow: [
          BoxShadow(
            color: scheme.primary.withValues(alpha: 0.30),
            blurRadius: size * 0.45,
            offset: Offset(0, size * 0.16),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(r),
        child: Stack(
          children: [
            // 左上斜向高光，让纯色渐变多一点材质感。
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.center,
                    colors: [
                      Colors.white.withValues(alpha: 0.16),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            // 右上柔光球。
            Positioned(
              right: -size * 0.18,
              top: -size * 0.20,
              child: Container(
                width: size * 0.72,
                height: size * 0.72,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.10),
                ),
              ),
            ),
            // 内侧亮边，图标缩到 24dp 时边缘不会糊。
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(r),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.18),
                    width: ring,
                  ),
                ),
              ),
            ),
            Center(
              child: CustomPaint(
                size: Size.square(size * 0.72),
                painter: _BrandGlyphPainter(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 品牌图形：菱形学士帽 + 帽穗 + 三根上升柱，坐标统一按 0～1 归一化。
class _BrandGlyphPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    double x(double t) => t * w;
    double y(double t) => t * h;

    // 学士帽（菱形）。
    final cap = Path()
      ..moveTo(x(0.08), y(0.30))
      ..lineTo(x(0.50), y(0.09))
      ..lineTo(x(0.92), y(0.30))
      ..lineTo(x(0.50), y(0.51))
      ..close();
    canvas.drawPath(cap, Paint()..color = Colors.white.withValues(alpha: 0.96));

    // 帽穗：右角垂下，末端一颗小圆。
    final tassel = Paint()
      ..color = Colors.white.withValues(alpha: 0.88)
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.052
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(x(0.92), y(0.31)), Offset(x(0.92), y(0.44)), tassel);
    canvas.drawCircle(
      Offset(x(0.92), y(0.475)),
      w * 0.042,
      Paint()..color = Colors.white.withValues(alpha: 0.88),
    );

    // 三根逐级上升的柱子。
    const barWidth = 0.16;
    const gap = 0.075;
    const left0 = 0.1525; // 让三根柱子整体居中：(1 - (3*0.16 + 2*0.075)) / 2
    const bottoms = 0.93;
    final tops = [0.735, 0.645, 0.545];
    final alphas = [0.82, 0.91, 1.0];
    for (var i = 0; i < 3; i++) {
      final left = x(left0 + i * (barWidth + gap));
      final rect = Rect.fromLTRB(
        left,
        y(tops[i]),
        left + x(barWidth),
        y(bottoms),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(x(barWidth) * 0.34)),
        Paint()..color = Colors.white.withValues(alpha: alphas[i]),
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 按压反馈：指针按下时轻微缩小，松开回弹。
///
/// 用 [Listener] 而不是手势识别器，避免和按钮自身的点击手势竞争；
/// 缩放走 [Transform]，不影响布局，因此不会引起重排或测试中的溢出。
class PressScale extends StatefulWidget {
  const PressScale({
    super.key,
    required this.child,
    this.scale = 0.97,
    this.enabled = true,
  });

  final Widget child;
  final double scale;
  final bool enabled;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _pressed = false;

  void _set(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: widget.enabled ? (_) => _set(true) : null,
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedScale(
        scale: _pressed && widget.enabled ? widget.scale : 1,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

/// 通用卡片容器：圆角、低对比描边、轻投影，并在桌面端提供悬浮反馈。
class AppCard extends StatefulWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.color,
    this.onTap,
    this.borderSide,
    this.gradient,
    this.radius = 20,
    this.showShadow = true,
    this.clipBehavior = Clip.antiAlias,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final VoidCallback? onTap;
  final BorderSide? borderSide;
  final Gradient? gradient;
  final double radius;
  final bool showShadow;
  final Clip clipBehavior;

  @override
  State<AppCard> createState() => _AppCardState();
}

class _AppCardState extends State<AppCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final palette = context.palette;
    final border =
        widget.borderSide ??
        BorderSide(
          color: scheme.outlineVariant.withValues(alpha: isDark ? 0.9 : 0.82),
        );
    final shadowAlpha = isDark ? 0.16 : 0.055;
    final elevated = widget.onTap != null && _hover;

    final decoration = BoxDecoration(
      color: widget.gradient == null
          ? (widget.color ?? theme.cardTheme.color)
          : null,
      gradient: widget.gradient,
      borderRadius: BorderRadius.circular(widget.radius),
      border: Border.fromBorderSide(border),
      boxShadow: widget.showShadow
          ? [
              BoxShadow(
                color: palette.softShadow.withValues(
                  alpha: elevated ? shadowAlpha + 0.025 : shadowAlpha,
                ),
                blurRadius: elevated ? 24 : 16,
                offset: Offset(0, elevated ? 10 : 5),
              ),
              if (!isDark)
                BoxShadow(
                  color: Colors.white.withValues(alpha: 0.65),
                  blurRadius: 1,
                  offset: const Offset(0, -1),
                ),
            ]
          : null,
    );

    final content = Padding(padding: widget.padding, child: widget.child);

    return MouseRegion(
      onEnter: widget.onTap == null
          ? null
          : (_) => setState(() => _hover = true),
      onExit: widget.onTap == null
          ? null
          : (_) => setState(() => _hover = false),
      cursor: widget.onTap == null
          ? MouseCursor.defer
          : SystemMouseCursors.click,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 170),
        curve: Curves.easeOut,
        decoration: decoration,
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(widget.radius),
          clipBehavior: widget.clipBehavior,
          child: widget.onTap == null
              ? content
              : InkWell(onTap: widget.onTap, child: content),
        ),
      ),
    );
  }
}

/// 同一行两张卡等高：左卡决定行高，右卡 fill 到同高。
///
/// 与数据概览页的 2×2 栅格同一套思路：用 [Table] 先测出较高卡的行高，
/// 再让较矮卡 fill，避免“同一行两张卡底边一高一低”。
/// 默认左卡更高；若右卡更高，把 [leftIsTaller] 设为 false。
class EqualHeightRow extends StatelessWidget {
  const EqualHeightRow({
    super.key,
    required this.left,
    required this.right,
    this.leftFlex = 3,
    this.rightFlex = 2,
    this.gap = 16,
    this.leftIsTaller = true,
  });

  final Widget left;
  final Widget right;
  final int leftFlex;
  final int rightFlex;
  final double gap;
  final bool leftIsTaller;

  @override
  Widget build(BuildContext context) {
    return Table(
      columnWidths: <int, TableColumnWidth>{
        0: FlexColumnWidth(leftFlex.toDouble()),
        1: FixedColumnWidth(gap),
        2: FlexColumnWidth(rightFlex.toDouble()),
      },
      children: [
        TableRow(
          children: [
            TableCell(
              verticalAlignment: leftIsTaller
                  ? TableCellVerticalAlignment.top
                  : TableCellVerticalAlignment.fill,
              child: left,
            ),
            const TableCell(child: SizedBox.shrink()),
            TableCell(
              verticalAlignment: leftIsTaller
                  ? TableCellVerticalAlignment.fill
                  : TableCellVerticalAlignment.top,
              child: right,
            ),
          ],
        ),
      ],
    );
  }
}

/// 带标题与可选操作按钮的区块标题。
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.icon,
    this.accent,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final IconData? icon;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tone = accent ?? scheme.primary;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (icon != null) ...[
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  tone.withValues(alpha: 0.18),
                  tone.withValues(alpha: 0.07),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: tone.withValues(alpha: 0.14)),
            ),
            child: Icon(icon, size: 17, color: tone),
          ),
          const SizedBox(width: 11),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.1,
                  height: 1.25,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 3),
                Text(
                  subtitle!,
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.45,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 12), trailing!],
      ],
    );
  }
}

/// 顶部统计卡片。
class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    this.suffix,
    this.footer,
    this.highlight = false,
    this.progress,
  });

  final String label;
  final String value;
  final String? suffix;
  final IconData icon;
  final Color color;
  final Widget? footer;
  final bool highlight;

  /// 可选的 0~1 指标进度，用于在数字下方补充一个轻量的可视化。
  final double? progress;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 15, 16, 14),
      gradient: LinearGradient(
        colors: [
          color.withValues(alpha: isDark ? 0.15 : (highlight ? 0.24 : 0.12)),
          color.withValues(alpha: isDark ? 0.035 : 0.03),
        ],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      borderSide: BorderSide(
        color: color.withValues(
          alpha: isDark ? 0.18 : (highlight ? 0.36 : 0.22),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      color.withValues(alpha: 0.22),
                      color.withValues(alpha: 0.08),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: color.withValues(alpha: 0.17)),
                ),
                child: Icon(icon, size: 17, color: color),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.2,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 13),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                value,
                style: TextStyle(
                  fontFamily: 'Manrope',
                  fontSize: 27,
                  fontWeight: FontWeight.w800,
                  color: highlight ? color : scheme.onSurface,
                  height: 1.0,
                  letterSpacing: -0.8,
                ),
              ),
              if (suffix != null) ...[
                const SizedBox(width: 3),
                Text(
                  suffix!,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
          if (footer != null) ...[const SizedBox(height: 9), footer!],
          if (progress != null) ...[
            const SizedBox(height: 9),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: SizedBox(
                height: 3,
                child: LinearProgressIndicator(
                  value: progress!.clamp(0.0, 1.0),
                  backgroundColor: scheme.surfaceContainerHigh,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    color.withValues(alpha: 0.78),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 等级徽标：A / B / C / D / F。
class GradeBadge extends StatelessWidget {
  const GradeBadge({super.key, required this.grade, this.size = 30});

  final String grade;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = AppTheme.gradeColor(grade);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            color.withValues(alpha: 0.18),
            color.withValues(alpha: 0.08),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(size * 0.32),
        border: Border.all(color: color.withValues(alpha: 0.30)),
      ),
      child: Text(
        grade,
        style: TextStyle(
          fontFamily: 'Manrope',
          color: color,
          fontWeight: FontWeight.w800,
          fontSize: size * 0.45,
          height: 1,
        ),
      ),
    );
  }
}

/// 风险徽标。
class RiskChip extends StatelessWidget {
  const RiskChip({
    super.key,
    required this.level,
    this.score,
    this.compact = false,
  });

  final int level;
  final double? score;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final color = context.palette.riskColor(level);
    final label = AppTheme.riskLabel(level);
    return Container(
      padding: EdgeInsets.fromLTRB(
        compact ? 8 : 10,
        compact ? 3.5 : 4,
        compact ? 8 : 10,
        compact ? 5.5 : 6,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.24)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(
            score == null ? label : '$label ${score!.toStringAsFixed(0)}',
            style: TextStyle(
              fontFamily: 'Manrope',
              fontSize: compact ? 10 : 10.5,
              height: 1.0,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

/// 通用小标签。
class Pill extends StatelessWidget {
  const Pill({
    super.key,
    required this.label,
    required this.color,
    this.icon,
    this.filled = false,
  });

  final String label;
  final Color color;
  final IconData? icon;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Container(
      // 汉字在行盒内偏下，上下留白按 4.5 / 6.5 补偿，视觉上才居中
      padding: const EdgeInsets.fromLTRB(9, 4.5, 9, 6.5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: filled ? 0.14 : 0.075),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.20)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontFamily: 'Manrope',
              fontSize: 10.5,
              height: 1.0,
              fontWeight: FontWeight.w700,
              color: color,
              letterSpacing: 0.1,
            ),
          ),
        ],
      ),
    );
  }
}

/// 简易横向成绩条，可视化单科成绩。
///
/// [width] 为 null 时自动占满父级剩余宽度（窄屏弹窗、卡片内使用），
/// 显式传入时保持固定宽度（桌面表格对齐）。
class ScoreBar extends StatelessWidget {
  const ScoreBar({
    super.key,
    required this.score,
    required this.color,
    this.width = 120,
    this.showValue = true,
  });

  final double score;
  final Color color;
  final double? width;
  final bool showValue;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bar = SizedBox(
      height: 7,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: Stack(
          children: [
            Container(
              color: scheme.surfaceContainerHighest.withValues(alpha: 0.8),
            ),
            FractionallySizedBox(
              widthFactor: (score / 100).clamp(0.0, 1.0),
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [color.withValues(alpha: 0.72), color],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    return Row(
      children: [
        if (width == null)
          Expanded(child: bar)
        else
          SizedBox(width: width, child: bar),
        if (showValue) ...[
          const SizedBox(width: 7),
          SizedBox(
            width: 38,
            child: Text(
              score.toStringAsFixed(1),
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontFamily: 'Manrope',
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// 空状态。
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    this.icon = Icons.inbox_outlined,
    required this.title,
    this.message,
    this.action,
    this.compact = false,
  });

  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(
          vertical: compact ? 24 : 44,
          horizontal: 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: compact ? 58 : 72,
              height: compact ? 58 : 72,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [
                    scheme.primary.withValues(alpha: 0.14),
                    scheme.secondary.withValues(alpha: 0.05),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                border: Border.all(
                  color: scheme.primary.withValues(alpha: 0.10),
                ),
              ),
              child: Container(
                width: compact ? 38 : 46,
                height: compact ? 38 : 46,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Theme.of(context).cardTheme.color,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: scheme.primary.withValues(alpha: 0.10),
                      blurRadius: 14,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: Icon(
                  icon,
                  size: compact ? 21 : 24,
                  color: scheme.primary.withValues(alpha: 0.82),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              style: TextStyle(
                fontSize: compact ? 13.5 : 15,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.1,
              ),
              textAlign: TextAlign.center,
            ),
            if (message != null) ...[
              const SizedBox(height: 6),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11.5,
                  color: scheme.onSurfaceVariant,
                  height: 1.65,
                ),
              ),
            ],
            if (action != null) ...[const SizedBox(height: 16), action!],
          ],
        ),
      ),
    );
  }
}

/// 加载状态。
class LoadingView extends StatelessWidget {
  const LoadingView({super.key, this.message = '正在加载数据…'});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 30,
            height: 30,
            child: CircularProgressIndicator(strokeWidth: 2.6),
          ),
          const SizedBox(height: 14),
          Text(
            message,
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// 错误状态，提供重试入口。
class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.error_outline_rounded,
              size: 38,
              color: scheme.error.withValues(alpha: 0.8),
            ),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12.5,
                color: scheme.onSurfaceVariant,
                height: 1.6,
              ),
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded, size: 17),
                label: const Text('重新加载'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 键值信息行。
class InfoLine extends StatelessWidget {
  const InfoLine({
    super.key,
    required this.label,
    required this.value,
    this.valueColor,
    this.valueStyle,
  });

  final String label;
  final String value;
  final Color? valueColor;
  final TextStyle? valueStyle;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 84,
            child: Text(
              label,
              style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style:
                  valueStyle ??
                  TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: valueColor ?? scheme.onSurface,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 趋势方向标签。
class TrendTag extends StatelessWidget {
  const TrendTag({
    super.key,
    required this.direction,
    required this.label,
    this.slope,
  });

  final int direction;
  final String label;
  final double? slope;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final color = direction > 0
        ? palette.success
        : direction < 0
        ? palette.danger
        : Theme.of(context).colorScheme.onSurfaceVariant;
    final icon = direction > 0
        ? Icons.trending_up_rounded
        : direction < 0
        ? Icons.trending_down_rounded
        : Icons.trending_flat_rounded;
    return Pill(
      label: slope == null
          ? label
          : '$label ${slope! >= 0 ? '+' : ''}${slope!.toStringAsFixed(1)}',
      color: color,
      icon: icon,
    );
  }
}
