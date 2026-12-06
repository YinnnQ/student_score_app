import 'dart:math' as math;

import 'package:flutter/material.dart';

/// 一条柱状图数据。
class ChartBar {
  const ChartBar({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final double value;
  final Color color;
}

/// 一条折线图数据。
class ChartPoint {
  const ChartPoint({required this.label, required this.value});

  final String label;
  final double value;
}

/// 环形图分段数据。
class ChartSegment {
  const ChartSegment({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final int value;
  final Color color;
}

/// 数值转读屏文案：整数不带小数，其余最多保留两位并去掉末尾 0。
String _fmtNum(double v) {
  if (v == v.roundToDouble()) return v.toStringAsFixed(0);
  final s = v.toStringAsFixed(2);
  return s.endsWith('0') ? s.substring(0, s.length - 1) : s;
}

TextPainter _text(String text, TextStyle style, {double maxWidth = 120}) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    maxLines: 1,
    ellipsis: '…',
  )..layout(maxWidth: maxWidth);
  return painter;
}

/// 柱状图：用于分数段分布、课程平均分对比。
///
/// 宽度自适应父容器：窄屏自动缩小标签字号，避免文字被截断；
/// 绘制结果包在 [RepaintBoundary] 中，动画重绘不会影响页面其它部分。
class BarChart extends StatelessWidget {
  const BarChart({
    super.key,
    required this.bars,
    this.height = 190,
    this.showValue = true,
    this.maxValue,
    this.labelStyle,
    this.semanticsLabel,
  });

  final List<ChartBar> bars;
  final double height;
  final bool showValue;
  final double? maxValue;
  final TextStyle? labelStyle;

  /// 读屏器朗读的图表描述；为空时按数据自动生成。
  final String? semanticsLabel;

  String get _semanticText {
    if (semanticsLabel != null) return semanticsLabel!;
    final parts = bars.map((b) => '${b.label} ${_fmtNum(b.value)}').join('，');
    return '柱状图：$parts';
  }

  @override
  Widget build(BuildContext context) =>
      Semantics(container: true, label: _semanticText, child: _chart(context));

  Widget _chart(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final narrow = constraints.maxWidth < 420;
        final style =
            labelStyle ??
            TextStyle(
              fontSize: narrow ? 10 : 11.5,
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w500,
            );
        return SizedBox(
          height: height,
          child: RepaintBoundary(
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: 1),
              duration: const Duration(milliseconds: 650),
              curve: Curves.easeOutCubic,
              builder: (context, t, _) {
                return CustomPaint(
                  painter: _BarChartPainter(
                    bars: bars,
                    progress: t,
                    showValue: showValue,
                    maxValue: maxValue,
                    labelStyle: style,
                    gridColor: scheme.outlineVariant.withValues(alpha: 0.5),
                    valueStyle: TextStyle(
                      fontSize: narrow ? 10 : 11,
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurface,
                    ),
                    isDark: Theme.of(context).brightness == Brightness.dark,
                  ),
                  size: Size.infinite,
                );
              },
            ),
          ),
        );
      },
    );
  }
}

class _BarChartPainter extends CustomPainter {
  _BarChartPainter({
    required this.bars,
    required this.progress,
    required this.showValue,
    required this.maxValue,
    required this.labelStyle,
    required this.gridColor,
    required this.valueStyle,
    required this.isDark,
  });

  final List<ChartBar> bars;
  final double progress;
  final bool showValue;
  final double? maxValue;
  final TextStyle labelStyle;
  final Color gridColor;
  final TextStyle valueStyle;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    if (bars.isEmpty) return;
    const bottomSpace = 28.0;
    const topSpace = 26.0;
    final chartHeight = size.height - bottomSpace - topSpace;
    final baselineY = topSpace + chartHeight;
    final maxV =
        maxValue ?? bars.map((b) => b.value).fold<double>(0, math.max) * 1.18;
    final safeMax = maxV <= 0 ? 1.0 : maxV;

    // 淡网格线：只保留阅读所需的水平参考，不抢视觉焦点。
    final gridPaint = Paint()
      ..color = gridColor.withValues(alpha: 0.55)
      ..strokeWidth = 1;
    for (var i = 0; i <= 3; i++) {
      final y = topSpace + chartHeight * i / 3;
      _drawDashed(
        canvas,
        Offset(0, y),
        Offset(size.width, y),
        gridPaint,
        dash: 3,
        gap: 6,
      );
    }

    // 基线：一根略实于网格的细线，给柱体一个稳定的落点。
    // 原来的整根浅色“轨道”会让图表变成五支试管，也与顶部高光叠加成
    // 两层装饰，因此这里改为“基线 + 实色柱体”的更干净的画法。
    canvas.drawLine(
      Offset(0, baselineY),
      Offset(size.width, baselineY),
      Paint()
        ..color = gridColor.withValues(alpha: 0.9)
        ..strokeWidth = 1,
    );

    final slot = size.width / bars.length;
    final barWidth = math.min(slot * 0.44, 52.0);
    for (var i = 0; i < bars.length; i++) {
      final bar = bars[i];
      final ratio = (bar.value / safeMax).clamp(0.0, 1.0) * progress;
      final h = chartHeight * ratio;
      final left = slot * i + (slot - barWidth) / 2;

      if (h > 0.5) {
        final top = baselineY - h;
        final radiusTop = math.min(barWidth * 0.34, h / 2);
        final radiusBottom = math.min(4.0, h / 2);
        final rect = RRect.fromRectAndCorners(
          Rect.fromLTWH(left, top, barWidth, h),
          // 圆角顶 + 小圆角底：柱子像站在基线上的“柱”，而不是漂浮的胶囊。
          topLeft: Radius.circular(radiusTop),
          topRight: Radius.circular(radiusTop),
          bottomLeft: Radius.circular(radiusBottom),
          bottomRight: Radius.circular(radiusBottom),
        );
        // 柱体同色的柔和投影：让柱子从卡片上浮起来，同时把颜色带到基线附近。
        canvas.drawRRect(
          rect.shift(const Offset(0, 4)),
          Paint()
            ..color = bar.color.withValues(alpha: isDark ? 0.12 : 0.18)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
        );
        // 顶部 14% 提亮 → 55% 回到纯色 → 底部 2% 压深：
        // 颜色仍是图例色，只是多一层柱体自身的光影，没有额外的白色贴片。
        canvas.drawRRect(
          rect,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color.lerp(bar.color, Colors.white, isDark ? 0.09 : 0.14)!,
                bar.color,
                Color.lerp(bar.color, Colors.black, isDark ? 0.10 : 0.02)!,
              ],
              stops: const [0.0, 0.55, 1.0],
            ).createShader(Rect.fromLTWH(left, top, barWidth, math.max(h, 1))),
        );
      }

      if (showValue) {
        final isWhole = (bar.value - bar.value.roundToDouble()).abs() < 0.001;
        final tp = _text(
          isWhole ? bar.value.toStringAsFixed(0) : bar.value.toStringAsFixed(1),
          valueStyle,
          maxWidth: slot,
        );
        const padX = 6.0;
        const padY = 3.0;
        final chipW = tp.width + padX * 2;
        final chipH = tp.height + padY * 2;
        final chipLeft = left + barWidth / 2 - chipW / 2;
        final chipTop = math.max(0.0, baselineY - h - 6 - chipH);
        final chip = RRect.fromRectAndRadius(
          Rect.fromLTWH(chipLeft, chipTop, chipW, chipH),
          const Radius.circular(7),
        );
        // 数值不再悬空：放进与柱体同色的浅色胶囊里，形成“柱体 + 数值”的组。
        canvas.drawRRect(
          chip,
          Paint()..color = bar.color.withValues(alpha: isDark ? 0.26 : 0.13),
        );
        canvas.drawRRect(
          chip,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1
            ..color = bar.color.withValues(alpha: isDark ? 0.42 : 0.28),
        );
        tp.paint(
          canvas,
          Offset(
            chipLeft + (chipW - tp.width) / 2,
            chipTop + (chipH - tp.height) / 2,
          ),
        );
      }

      final lp = _text(bar.label, labelStyle, maxWidth: slot - 2);
      lp.paint(
        canvas,
        Offset(slot * i + (slot - lp.width) / 2, size.height - bottomSpace + 9),
      );
    }
  }

  void _drawDashed(
    Canvas canvas,
    Offset start,
    Offset end,
    Paint paint, {
    double dash = 4,
    double gap = 5,
  }) {
    final delta = end - start;
    final distance = delta.distance;
    if (distance <= 0) return;
    final direction = delta / distance;
    var current = 0.0;
    while (current < distance) {
      final segmentEnd = math.min(current + dash, distance);
      canvas.drawLine(
        start + direction * current,
        start + direction * segmentEnd,
        paint,
      );
      current += dash + gap;
    }
  }

  @override
  bool shouldRepaint(_BarChartPainter old) =>
      old.progress != progress ||
      old.bars != bars ||
      old.maxValue != maxValue ||
      old.isDark != isDark;
}

/// 折线图的下一次预测点：虚线终点、可选阴影区间与数据标签。
class ChartPrediction {
  const ChartPrediction({
    required this.value,
    this.label = '预测',
    this.caption = '预测',
    this.low,
    this.high,
  });

  /// 预测值。
  final double value;

  /// 横轴标签。
  final String label;

  /// 数据点标签前缀，最终显示为“预测 82.4”。
  final String caption;

  /// 预测波动区间（可选），两者同时提供时才绘制阴影带。
  final double? low;
  final double? high;

  bool get hasBand => low != null && high != null && high! > low!;
}

/// 折线图：用于历次考试平均分趋势，可选绘制下一次考试的预测虚线与波动带。
///
/// 与 [BarChart] 一样宽度自适应：窄屏下坐标轴与数值标签自动降字号，
/// 并包一层 [RepaintBoundary] 隔离重绘。
class LineChart extends StatelessWidget {
  const LineChart({
    super.key,
    required this.points,
    this.height = 210,
    this.color,
    this.showArea = true,
    this.minY,
    this.maxY,
    this.prediction,
    this.semanticsLabel,
  });

  final List<ChartPoint> points;
  final double height;
  final Color? color;
  final bool showArea;
  final double? minY;
  final double? maxY;

  /// 下一次考试的预测点；为空时保持原来的纯折线外观。
  final ChartPrediction? prediction;

  /// 读屏器朗读的图表描述；为空时按数据自动生成。
  final String? semanticsLabel;

  String get _semanticText {
    if (semanticsLabel != null) return semanticsLabel!;
    final parts = points.map((p) => '${p.label} ${_fmtNum(p.value)}').join('，');
    final pred = prediction;
    final tail = pred == null ? '' : '；${pred.caption} ${_fmtNum(pred.value)}';
    return '折线图：$parts$tail';
  }

  @override
  Widget build(BuildContext context) =>
      Semantics(container: true, label: _semanticText, child: _chart(context));

  Widget _chart(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final lineColor = color ?? scheme.primary;
    return LayoutBuilder(
      builder: (context, constraints) {
        final narrow = constraints.maxWidth < 420;
        return SizedBox(
          height: height,
          child: RepaintBoundary(
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: 1),
              duration: const Duration(milliseconds: 750),
              curve: Curves.easeOutCubic,
              builder: (context, t, _) => CustomPaint(
                painter: _LineChartPainter(
                  points: points,
                  prediction: prediction,
                  progress: t,
                  color: lineColor,
                  showArea: showArea,
                  ringColor: scheme.surface,
                  gridColor: scheme.outlineVariant.withValues(alpha: 0.55),
                  axisTextStyle: TextStyle(
                    fontSize: narrow ? 9.5 : 11,
                    color: scheme.onSurfaceVariant,
                  ),
                  valueTextStyle: TextStyle(
                    fontSize: narrow ? 10 : 11.5,
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurface,
                  ),
                  predictionTextStyle: TextStyle(
                    fontSize: narrow ? 10 : 11,
                    fontWeight: FontWeight.w700,
                    color: lineColor.withValues(alpha: 0.60),
                  ),
                  minY: minY,
                  maxY: maxY,
                ),
                size: Size.infinite,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _LineChartPainter extends CustomPainter {
  _LineChartPainter({
    required this.points,
    required this.prediction,
    required this.progress,
    required this.color,
    required this.showArea,
    required this.ringColor,
    required this.gridColor,
    required this.axisTextStyle,
    required this.valueTextStyle,
    required this.predictionTextStyle,
    required this.minY,
    required this.maxY,
  });

  final List<ChartPoint> points;
  final ChartPrediction? prediction;
  final double progress;
  final Color color;
  final bool showArea;
  final Color ringColor;
  final Color gridColor;
  final TextStyle axisTextStyle;
  final TextStyle valueTextStyle;
  final TextStyle predictionTextStyle;
  final double? minY;
  final double? maxY;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;
    if (points.length < 2 && prediction == null) return;
    const leftPad = 34.0;
    const bottomPad = 26.0;
    const topPad = 24.0;
    const rightPad = 12.0;
    final w = size.width - leftPad - rightPad;
    final h = size.height - topPad - bottomPad;
    final hasPrediction = prediction != null;
    final slotCount = points.length + (hasPrediction ? 1 : 0);

    final values = <double>[
      ...points.map((p) => p.value),
      if (prediction != null) prediction!.value,
      if (prediction?.low != null) prediction!.low!,
      if (prediction?.high != null) prediction!.high!,
    ];
    var lo = minY ?? (values.reduce(math.min) - 4);
    var hi = maxY ?? (values.reduce(math.max) + 4);
    if (lo < 0) lo = 0;
    if (hi <= lo) hi = lo + 1;

    final gridPaint = Paint()
      ..color = gridColor.withValues(alpha: 0.55)
      ..strokeWidth = 1;
    for (var i = 0; i <= 3; i++) {
      final y = topPad + h * i / 3;
      _drawDashedLine(
        canvas,
        Offset(leftPad, y),
        Offset(leftPad + w, y),
        gridPaint,
      );
      final value = hi - (hi - lo) * i / 3;
      final tp = _text(
        value.toStringAsFixed(0),
        axisTextStyle,
        maxWidth: leftPad - 6,
      );
      tp.paint(canvas, Offset(leftPad - tp.width - 7, y - tp.height / 2));
    }

    final dx = slotCount > 1 ? w / (slotCount - 1) : 0.0;
    final offsets = <Offset>[];
    for (var i = 0; i < points.length; i++) {
      final x = leftPad + dx * i;
      final y = topPad + h - (points[i].value - lo) / (hi - lo) * h;
      offsets.add(Offset(x, y));
    }

    // 折线逐段绘制，形成绘制动画。
    final totalSegments = points.length - 1;
    final drawn = totalSegments * progress;
    final path = Path()..moveTo(offsets.first.dx, offsets.first.dy);
    if (totalSegments > 0) {
      for (var i = 0; i < totalSegments; i++) {
        final f = (drawn - i).clamp(0.0, 1.0);
        if (f <= 0) break;
        final start = offsets[i];
        final end = offsets[i + 1];
        final current = Offset.lerp(start, end, f)!;
        path.lineTo(current.dx, current.dy);
      }
    }

    if (showArea && totalSegments > 0) {
      final area = Path.from(path)
        ..lineTo(offsets.first.dx + dx * drawn, topPad + h)
        ..lineTo(leftPad, topPad + h)
        ..close();
      canvas.drawPath(
        area,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              color.withValues(alpha: 0.26),
              color.withValues(alpha: 0.035),
              color.withValues(alpha: 0.0),
            ],
            stops: const [0.0, 0.68, 1.0],
          ).createShader(Rect.fromLTWH(leftPad, topPad, w, h)),
      );
    }

    if (totalSegments > 0) {
      // 先画一层柔光，再覆盖主线条，让趋势线在浅色背景上更有层次。
      canvas.drawPath(
        path,
        Paint()
          ..color = color.withValues(alpha: 0.22)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7
          ..strokeCap = StrokeCap.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.8
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }

    for (var i = 0; i < offsets.length; i++) {
      final visible =
          totalSegments <= 0 || i / totalSegments <= progress + 0.001;
      if (!visible) continue;
      _paintPoint(canvas, offsets[i], color, ringColor);
      final tp = _text(
        points[i].value.toStringAsFixed(1),
        valueTextStyle,
        maxWidth: 60,
      );
      tp.paint(
        canvas,
        Offset(offsets[i].dx - tp.width / 2, offsets[i].dy - tp.height - 7),
      );
      final lp = _text(points[i].label, axisTextStyle, maxWidth: dx + 20);
      lp.paint(
        canvas,
        Offset(offsets[i].dx - lp.width / 2, size.height - bottomPad + 7),
      );
    }

    final pred = prediction;
    if (pred != null) {
      final predictionProgress = ((progress - 0.55) / 0.45).clamp(0.0, 1.0);
      if (predictionProgress > 0) {
        final predX = leftPad + dx * points.length;
        final predY = topPad + h - (pred.value - lo) / (hi - lo) * h;
        final predColor = color.withValues(alpha: 0.60);

        if (pred.hasBand) {
          final highY = topPad + h - (pred.high! - lo) / (hi - lo) * h;
          final lowY = topPad + h - (pred.low! - lo) / (hi - lo) * h;
          final band = Path()
            ..moveTo(offsets.last.dx, offsets.last.dy)
            ..lineTo(predX, highY)
            ..lineTo(predX, lowY)
            ..close();
          canvas.drawPath(
            band,
            Paint()..color = color.withValues(alpha: 0.10 * predictionProgress),
          );
        }

        _drawDashedLine(
          canvas,
          offsets.last,
          Offset(predX, predY),
          Paint()
            ..color = predColor.withValues(alpha: 0.60 * predictionProgress)
            ..strokeWidth = 2.0
            ..strokeCap = StrokeCap.round,
        );
        _paintPoint(canvas, Offset(predX, predY), predColor, ringColor);

        final caption = '${pred.caption} ${pred.value.toStringAsFixed(1)}';
        final cp = _text(caption, predictionTextStyle, maxWidth: 110);
        final captionX = (predX - cp.width / 2)
            .clamp(leftPad, math.max(leftPad, size.width - cp.width - 2))
            .toDouble();
        cp.paint(canvas, Offset(captionX, predY - cp.height - 9));

        final lp = _text(pred.label, axisTextStyle, maxWidth: dx + 20);
        final labelX = (predX - lp.width / 2)
            .clamp(leftPad, math.max(leftPad, size.width - lp.width - 2))
            .toDouble();
        lp.paint(canvas, Offset(labelX, size.height - bottomPad + 7));
      }
    }
  }

  void _paintPoint(Canvas canvas, Offset offset, Color fill, Color ring) {
    canvas.drawCircle(offset, 5.5, Paint()..color = ring);
    canvas.drawCircle(offset, 3.6, Paint()..color = fill);
  }

  void _drawDashedLine(Canvas canvas, Offset start, Offset end, Paint paint) {
    final delta = end - start;
    final distance = delta.distance;
    if (distance <= 0) return;
    final direction = delta / distance;
    const dash = 6.0;
    const gap = 4.0;
    var progress = 0.0;
    while (progress < distance) {
      final segmentEnd = math.min(progress + dash, distance);
      canvas.drawLine(
        start + direction * progress,
        start + direction * segmentEnd,
        paint,
      );
      progress += dash + gap;
    }
  }

  @override
  bool shouldRepaint(_LineChartPainter old) =>
      old.progress != progress ||
      old.points != points ||
      old.prediction != prediction ||
      old.color != color ||
      old.ringColor != ringColor;
}

/// 环形图：用于等级占比。
class DonutChart extends StatelessWidget {
  const DonutChart({
    super.key,
    required this.segments,
    this.size = 170,
    this.strokeWidth = 22,
    this.centerTitle,
    this.centerValue,
    this.semanticsLabel,
    this.selectedIndex,
    this.onSegmentTap,
    this.segmentGap = 3,
  });

  final List<ChartSegment> segments;
  final double size;
  final double strokeWidth;
  final String? centerTitle;
  final String? centerValue;

  /// 读屏器朗读的图表描述；为空时按数据自动生成。
  final String? semanticsLabel;

  /// 高亮的扇区下标；其余扇区会降低透明度。
  final int? selectedIndex;

  /// 点击环上的扇区时回调；为空时环形图不可点击。
  final ValueChanged<int>? onSegmentTap;

  /// 扇区之间的视觉间距（dp），用圆角端点 + 内缩实现。
  final double segmentGap;

  int get _total => segments.fold<int>(0, (a, s) => a + s.value);

  String get _semanticText {
    if (semanticsLabel != null) return semanticsLabel!;
    final parts = segments.map((s) => '${s.label} ${s.value} 人').join('，');
    return '环形图：$parts，合计 $_total 人';
  }

  @override
  Widget build(BuildContext context) =>
      Semantics(container: true, label: _semanticText, child: _chart(context));

  Widget _chart(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final ring = RepaintBoundary(
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0, end: 1),
                duration: const Duration(milliseconds: 700),
                curve: Curves.easeOutCubic,
                builder: (context, t, _) => CustomPaint(
                  painter: _DonutPainter(
                    segments: segments,
                    progress: t,
                    strokeWidth: strokeWidth,
                    emptyColor: scheme.surfaceContainerHighest,
                    selectedIndex: selectedIndex,
                    gap: segmentGap,
                  ),
                ),
              ),
            ),
            _center(scheme),
          ],
        ),
      ),
    );
    if (onSegmentTap == null) return ring;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (details) {
          final index = _hitTest(details.localPosition);
          if (index != null) onSegmentTap!(index);
        },
        child: ring,
      ),
    );
  }

  Widget _center(ColorScheme scheme) {
    final selected =
        selectedIndex != null &&
            selectedIndex! >= 0 &&
            selectedIndex! < segments.length
        ? segments[selectedIndex!]
        : null;
    final value = selected != null ? '${selected.value}' : centerValue;
    final title = selected != null
        ? '${selected.label} 级 · ${_total == 0 ? 0 : (selected.value / _total * 100).round()}%'
        : centerTitle;
    if (value == null && title == null) return const SizedBox.shrink();
    return ExcludeSemantics(
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 180),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.94, end: 1).animate(animation),
            child: child,
          ),
        ),
        child: Column(
          key: ValueKey<String>('$value|$title'),
          mainAxisSize: MainAxisSize.min,
          children: [
            if (value != null)
              Text(
                value,
                style: TextStyle(
                  fontFamily: 'Manrope',
                  fontSize: size < 140 ? 21 : 24,
                  height: 1.0,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                  color: scheme.onSurface,
                ),
              ),
            if (title != null) ...[
              const SizedBox(height: 3),
              Text(
                title,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: size < 140 ? 10 : 10.5,
                  height: 1.2,
                  fontWeight: FontWeight.w500,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  int? _hitTest(Offset local) {
    final center = Offset(size / 2, size / 2);
    final delta = local - center;
    final distance = delta.distance;
    final outer = size / 2 + 2;
    final inner = size / 2 - strokeWidth - 2;
    if (distance < inner || distance > outer) return null;
    final total = _total;
    if (total == 0) return null;
    var angle = math.atan2(delta.dy, delta.dx) + math.pi / 2;
    if (angle < 0) angle += math.pi * 2;
    var acc = 0.0;
    for (var i = 0; i < segments.length; i++) {
      final sweep = math.pi * 2 * segments[i].value / total;
      if (angle >= acc && angle < acc + sweep) return i;
      acc += sweep;
    }
    return null;
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter({
    required this.segments,
    required this.progress,
    required this.strokeWidth,
    required this.emptyColor,
    required this.selectedIndex,
    required this.gap,
  });

  final List<ChartSegment> segments;
  final double progress;
  final double strokeWidth;
  final Color emptyColor;
  final int? selectedIndex;
  final double gap;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.shortestSide - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);
    final total = segments.fold<int>(0, (acc, s) => acc + s.value);

    if (total == 0) {
      canvas.drawArc(
        rect,
        -math.pi / 2,
        math.pi * 2,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.round
          ..color = emptyColor,
      );
      return;
    }

    final gapAngle = gap / radius;
    final capAngle = (strokeWidth / 2) / radius;
    // 保留原版圆角扇区；仅对“1~2 人”的小扇区做最小角度补偿，
    // 补偿量从最大扇区借，不改变总人数与图例。
    final minSweep = capAngle * 2 + gapAngle + 0.05;
    final baseSweeps = List<double>.filled(segments.length, 0);
    for (var i = 0; i < segments.length; i++) {
      baseSweeps[i] = segments[i].value <= 0
          ? 0
          : math.pi * 2 * segments[i].value / total;
    }
    for (var i = 0; i < segments.length; i++) {
      if (baseSweeps[i] <= 0 || baseSweeps[i] >= minSweep) continue;
      final deficit = minSweep - baseSweeps[i];
      var donor = -1;
      for (var j = 0; j < baseSweeps.length; j++) {
        if (baseSweeps[j] <= minSweep) continue;
        if (donor < 0 || baseSweeps[j] > baseSweeps[donor]) donor = j;
      }
      if (donor >= 0) {
        baseSweeps[donor] -= deficit;
        baseSweeps[i] += deficit;
      }
    }

    var start = -math.pi / 2;
    for (var i = 0; i < segments.length; i++) {
      final segment = segments[i];
      if (segment.value <= 0) continue;
      final rawSweep = baseSweeps[i] * progress;
      final sweep = rawSweep;
      if (sweep <= 0) {
        start += rawSweep;
        continue;
      }

      final inset = capAngle + gapAngle / 2;
      final paintedSweep = sweep - inset * 2;
      final dimmed = selectedIndex != null && selectedIndex != i;
      final alpha = dimmed ? 0.28 : 1.0;
      final base = segment.color;
      final light = Color.lerp(
        base,
        Colors.white,
        0.16,
      )!.withValues(alpha: alpha);
      final dark = Color.lerp(
        base,
        Colors.black,
        0.06,
      )!.withValues(alpha: alpha);
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..shader = LinearGradient(
          colors: [
            light,
            base.withValues(alpha: alpha),
            dark,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(rect);

      if (paintedSweep > 0.005) {
        if (selectedIndex == i) {
          canvas.drawArc(
            rect,
            start + inset,
            paintedSweep,
            false,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = strokeWidth + 6
              ..strokeCap = StrokeCap.round
              ..color = base.withValues(alpha: 0.13),
          );
        }
        canvas.drawArc(rect, start + inset, paintedSweep, false, paint);
      } else if (progress >= 1) {
        final mid = start + sweep / 2;
        final dotCenter =
            center + Offset(math.cos(mid), math.sin(mid)) * radius;
        canvas.drawCircle(
          dotCenter,
          strokeWidth / 2,
          Paint()..color = base.withValues(alpha: alpha),
        );
      }
      start += rawSweep;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter old) =>
      old.progress != progress ||
      old.segments != segments ||
      old.strokeWidth != strokeWidth ||
      old.selectedIndex != selectedIndex ||
      old.gap != gap;
}

/// 迷你趋势线：用于列表中的趋势提示。
class Sparkline extends StatelessWidget {
  const Sparkline({
    super.key,
    required this.values,
    this.width = 84,
    this.height = 30,
    this.color,
    this.semanticsLabel,
  });

  final List<double> values;
  final double width;
  final double height;
  final Color? color;

  /// 读屏器朗读的趋势描述；为空时按数据自动生成。
  final String? semanticsLabel;

  String get _semanticText {
    if (semanticsLabel != null) return semanticsLabel!;
    final parts = values.map(_fmtNum).join('、');
    return '趋势：$parts';
  }

  @override
  Widget build(BuildContext context) =>
      Semantics(container: true, label: _semanticText, child: _chart(context));

  Widget _chart(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox(
        width: width,
        height: height,
        child: CustomPaint(
          painter: _SparklinePainter(
            values: values,
            color: color ?? Theme.of(context).colorScheme.primary,
            // 末点光环跟随卡片底色，深色主题下不再出现刺眼白点。
            haloColor: Theme.of(context).colorScheme.surface,
          ),
        ),
      ),
    );
  }
}

class _SparklinePainter extends CustomPainter {
  _SparklinePainter({
    required this.values,
    required this.color,
    required this.haloColor,
  });

  final List<double> values;
  final Color color;
  final Color haloColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final lo = values.reduce(math.min) - 1;
    final hi = values.reduce(math.max) + 1;
    final range = (hi - lo) <= 0 ? 1.0 : hi - lo;
    final dx = size.width / (values.length - 1);
    final path = Path();
    for (var i = 0; i < values.length; i++) {
      final x = dx * i;
      final y = size.height - (values[i] - lo) / range * size.height;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    final area = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: 0.20), color.withValues(alpha: 0.0)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round,
    );
    final last = Offset(
      size.width,
      size.height - (values.last - lo) / range * size.height,
    );
    canvas.drawCircle(last, 3.8, Paint()..color = haloColor);
    canvas.drawCircle(last, 2.4, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_SparklinePainter old) =>
      old.values != values || old.color != color;
}

/// 进度条：课程及格率、成绩占比等。
class ProgressBar extends StatelessWidget {
  const ProgressBar({
    super.key,
    required this.value,
    this.height = 7,
    this.color,
    this.background,
    this.semanticsLabel,
  });

  final double value;
  final double height;
  final Color? color;
  final Color? background;

  /// 读屏器朗读的进度含义（如“人工智能导论”）；为空时不加前缀，只报百分比。
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: semanticsLabel,
    value: '${(value.clamp(0.0, 1.0) * 100).round()}%',
    child: _bar(context),
  );

  Widget _bar(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: value.clamp(0.0, 1.0)),
        duration: const Duration(milliseconds: 550),
        curve: Curves.easeOutCubic,
        builder: (context, v, _) => SizedBox(
          height: height,
          child: Stack(
            children: [
              Positioned.fill(
                child: Container(
                  color: background ?? scheme.surfaceContainerHighest,
                ),
              ),
              FractionallySizedBox(
                widthFactor: v,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        (color ?? scheme.primary).withValues(alpha: 0.72),
                        color ?? scheme.primary,
                      ],
                    ),
                    borderRadius: BorderRadius.circular(height),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
