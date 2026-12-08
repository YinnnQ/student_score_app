import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../../core/plain_language.dart';
import '../../models/analysis.dart';
import '../../providers/student_provider.dart';
import '../../services/analytics_service.dart';
import '../pages/report_card_page.dart';
import '../responsive.dart';
import '../widgets/charts.dart';
import '../widgets/common.dart';

/// 学生成绩详情：历次趋势、单科成绩、预警原因与短板建议。
///
/// 宽屏为居中对话框，窄屏（Android）为全屏对话框：
/// - 四个指标卡在窄屏改为 2×2 网格；
/// - 单科成绩条自适应剩余宽度，不再使用固定像素宽；
/// - 正文整体可滚动，关闭按钮固定在底部。
class ScoreDetailDialog extends StatelessWidget {
  const ScoreDetailDialog({super.key, required this.analysis});

  final StudentAnalysis analysis;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = context.palette;
    final provider = context.watch<StudentProvider>();
    final size = MediaQuery.sizeOf(context);
    final width = (size.width * 0.66).clamp(560.0, 720.0);
    final height = (size.height * 0.86).clamp(520.0, 760.0);
    final exams = provider.sortedExams;
    final points = <ChartPoint>[
      for (var i = 0; i < exams.length; i++)
        if (analysis.examAverages[exams[i].id] != null)
          ChartPoint(
            label: exams[i].name,
            value: analysis.examAverages[exams[i].id]!,
          ),
    ];
    final predictionBand = points.length >= 2
        ? AnalyticsService.predictionBand(analysis.trend.history)
        : null;

    return AppDialogFrame(
      wideWidth: width,
      wideHeight: height,
      header: _header(context, scheme),
      footer: _footer(context, scheme, provider),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final metrics = <Widget>[
                _metricCard(
                  context,
                  label: '平均分',
                  value: analysis.average.toStringAsFixed(2),
                  icon: Icons.functions_rounded,
                  color: scheme.primary,
                ),
                _metricCard(
                  context,
                  label: '学分加权',
                  value: analysis.weightedAverage.toStringAsFixed(2),
                  icon: Icons.scale_rounded,
                  color: palette.navAccents[2],
                ),
                _metricCard(
                  context,
                  label: '班级排名',
                  value: '${analysis.rank} / ${provider.analyses.length}',
                  icon: Icons.emoji_events_outlined,
                  color: palette.gold,
                ),
                _metricCard(
                  context,
                  label: '风险分',
                  value: analysis.risk.score.toStringAsFixed(0),
                  icon: Icons.health_and_safety_outlined,
                  color: palette.riskColor(analysis.risk.level),
                ),
              ];
              // 窄屏两列，宽屏一行四列
              final columns = constraints.maxWidth < 420 ? 2 : 4;
              const spacing = 10.0;
              final itemWidth =
                  (constraints.maxWidth - spacing * (columns - 1)) / columns;
              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: [
                  for (final metric in metrics)
                    SizedBox(width: itemWidth, child: metric),
                ],
              );
            },
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              const Expanded(
                child: SectionHeader(
                  title: '历次考试平均分趋势',
                  subtitle: '根据历次考试的变化推算，虚线是下一次的预测',
                  icon: Icons.show_chart_rounded,
                ),
              ),
              TrendTag(
                direction: analysis.trend.direction,
                label: analysis.trend.label,
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (points.length >= 2) ...[
            LineChart(
              points: points,
              height: 165,
              prediction: ChartPrediction(
                value: analysis.trend.predicted,
                low: predictionBand?.low,
                high: predictionBand?.high,
                caption: '预测',
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '实线：历次考试平均分 · 虚线：下一次考试预测值'
              '${predictionBand == null ? '' : ' · 阴影：预测波动区间'}',
              style: TextStyle(fontSize: 10.5, color: scheme.onSurfaceVariant),
            ),
          ] else
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 18),
              child: EmptyState(
                icon: Icons.timeline_rounded,
                title: '数据不足，至少两次考试才能预测',
                message: '当前仅能读取到一次考试成绩，后续考试录入后即可查看趋势与预测',
                compact: true,
              ),
            ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Icon(Icons.insights_rounded, size: 16, color: scheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '按最近几次考试的变化推算，下一次平均分大约 '
                    '${analysis.trend.predicted.toStringAsFixed(1)} 分；'
                    '历史越稳定，这个估算越接近实际。',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: scheme.onSurfaceVariant,
                      height: 1.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const SectionHeader(
            title: '各科成绩与班级对比',
            subtitle: '进度条长度表示得分，右侧为与班级平均分的差值',
            icon: Icons.bar_chart_rounded,
          ),
          const SizedBox(height: 10),
          ...provider.courses.map((course) {
            final score = analysis.currentScores[course.id];
            if (score == null) return const SizedBox.shrink();
            final classStat = provider.courseStats
                .where((s) => s.course.id == course.id)
                .toList();
            final classAvg = classStat.isEmpty
                ? score
                : classStat.first.average;
            final delta = score - classAvg;
            final color = score >= 90
                ? const Color(0xFF12A576)
                : score >= 80
                ? const Color(0xFF2F6FED)
                : score >= 70
                ? const Color(0xFF7C5CE5)
                : score >= provider.passingLine
                ? const Color(0xFFE5A12E)
                : const Color(0xFFD1435B);
            final compact = context.isCompactLayout;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  SizedBox(
                    width: compact ? 88 : 96,
                    child: Text(
                      course.name,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Expanded(
                    // 窄屏不再固定 210dp 宽，改为占满剩余空间，避免溢出
                    child: ScoreBar(
                      score: score,
                      color: color,
                      width: compact ? null : 210,
                    ),
                  ),
                  SizedBox(
                    width: 58,
                    child: Text(
                      '${delta >= 0 ? '+' : ''}${delta.toStringAsFixed(1)}',
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: delta >= 0 ? palette.success : palette.danger,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
          const SizedBox(height: 14),
          if (analysis.weaknesses.isNotEmpty) ...[
            const SectionHeader(
              title: '短板诊断与改进建议',
              subtitle: '把每门课与班级平均水平比较，优先关注差距较大的课程',
              icon: Icons.medical_information_outlined,
            ),
            const SizedBox(height: 10),
            ...analysis.weaknesses.map(
              (w) => Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: palette.warning.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: palette.warning.withValues(alpha: 0.20),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.flag_outlined,
                              size: 15,
                              color: palette.warning,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              w.course.name,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        Text(
                          '得分 ${w.score.toStringAsFixed(1)} / 班均 ${w.classAverage.toStringAsFixed(1)} / '
                          '${gapToClassAverageText(w.delta)}',
                          style: TextStyle(
                            fontSize: 11,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      w.suggestion,
                      style: TextStyle(
                        fontSize: 11.8,
                        height: 1.6,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (analysis.risk.factors.isNotEmpty) ...[
            SectionHeader(
              title: '学业预警说明',
              subtitle:
                  '综合四个方面判断，关注分 ${analysis.risk.score.toStringAsFixed(0)} 分',
              icon: Icons.notification_important_outlined,
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: scheme.primary.withValues(alpha: 0.04),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: scheme.primary.withValues(alpha: 0.12),
                ),
              ),
              child: Column(
                children: [
                  for (var i = 0; i < analysis.risk.factors.length; i++)
                    Padding(
                      padding: EdgeInsets.only(
                        bottom: i == analysis.risk.factors.length - 1 ? 0 : 12,
                      ),
                      child: _factorDetailRow(
                        context,
                        analysis.risk.factors[i],
                        scheme,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            const SectionHeader(
              title: '干预建议',
              subtitle: '依据命中因子自动生成，可直接执行',
              icon: Icons.tips_and_updates_outlined,
            ),
            const SizedBox(height: 8),
            ...analysis.risk.suggestions.map(
              (s) => Padding(
                padding: const EdgeInsets.only(bottom: 7),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.check_circle_outline_rounded,
                      size: 15,
                      color: scheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        s,
                        style: TextStyle(
                          fontSize: 11.8,
                          height: 1.55,
                          color: scheme.onSurface,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _header(BuildContext context, ColorScheme scheme) {
    final riskColor = context.palette.riskColor(analysis.risk.level);
    final compact = context.isCompactLayout;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        compact ? 14 : 24,
        compact ? 14 : 20,
        compact ? 6 : 16,
        compact ? 12 : 18,
      ),
      child: Row(
        children: [
          Container(
            width: compact ? 40 : 46,
            height: compact ? 40 : 46,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [scheme.primary, scheme.primary.withValues(alpha: 0.6)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(compact ? 12 : 14),
            ),
            child: Text(
              analysis.student.name.isEmpty
                  ? '?'
                  : analysis.student.name.substring(0, 1),
              style: TextStyle(
                color: Colors.white,
                fontSize: compact ? 17 : 19,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          SizedBox(width: compact ? 11 : 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 5,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      analysis.student.name,
                      style: TextStyle(
                        fontSize: compact ? 15.5 : 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    GradeBadge(grade: analysis.grade, size: 25),
                    RiskChip(
                      level: analysis.risk.level,
                      score: analysis.risk.score,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${analysis.student.studentNo} · ${analysis.student.className} · ${analysis.student.age} 岁',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: scheme.onSurfaceVariant,
                  ),
                  maxLines: 2,
                ),
              ],
            ),
          ),
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: riskColor.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(Icons.analytics_outlined, size: 18, color: riskColor),
          ),
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close_rounded, size: 20),
            tooltip: '关闭',
          ),
        ],
      ),
    );
  }

  Widget _footer(
    BuildContext context,
    ColorScheme scheme,
    StudentProvider provider,
  ) {
    final compact = context.isCompactLayout;
    return Padding(
      padding: EdgeInsets.fromLTRB(compact ? 14 : 24, 10, compact ? 8 : 24, 12),
      child: Row(
        children: [
          if (!compact) ...[
            Expanded(
              child: Text(
                '数据来源：本地 SQLite 数据库 · ${provider.currentExam?.name ?? ''}',
                style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ] else
            const Spacer(),
          OutlinedButton.icon(
            onPressed: () => showReportCardDialog(context, analysis: analysis),
            icon: const Icon(Icons.assignment_ind_outlined, size: 16),
            label: const Text('成绩单'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 40),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              visualDensity: VisualDensity.compact,
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('关闭'),
          ),
        ],
      ),
    );
  }

  /// 四个方面明细行：关注点、占比、关注度、进度条与说明。
  Widget _factorDetailRow(
    BuildContext context,
    RiskFactor f,
    ColorScheme scheme,
  ) {
    final palette = context.palette;
    final color = f.score >= 70
        ? palette.danger
        : f.score >= 30
        ? palette.warning
        : palette.success;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            SizedBox(
              width: 78,
              child: Text(
                f.name,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Text(
              '占比 ${(f.weight * 100).round()}%',
              style: TextStyle(fontSize: 10, color: scheme.onSurfaceVariant),
            ),
            const Spacer(),
            Text(
              '关注度 ${f.score} 分',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        ProgressBar(value: f.score / 100, height: 6, color: color),
        const SizedBox(height: 4),
        Text(
          f.detail,
          style: TextStyle(
            fontSize: 10.5,
            height: 1.45,
            color: scheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  Widget _metricCard(
    BuildContext context, {
    required String label,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.16)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 13, color: color),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 10.5,
                    color: scheme.onSurfaceVariant,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: color,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
