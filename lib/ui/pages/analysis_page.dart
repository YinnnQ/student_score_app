import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/analysis.dart';
import '../../providers/student_provider.dart';
import '../../services/analytics_service.dart';
import '../dialogs/confirm_dialog.dart';
import '../widgets/charts.dart';
import '../widgets/common.dart';
import '../responsive.dart';

/// 成绩分析页：班级统计、分数段分布、历次考试趋势、课程对比与榜单。
class AnalysisPage extends StatelessWidget {
  const AnalysisPage({super.key, this.onAdd});

  /// 空态主按钮：直接打开新增学生表单。
  final VoidCallback? onAdd;

  Future<void> _resetDemoData(BuildContext context) async {
    final provider = context.read<StudentProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showConfirmDialog(
      context,
      title: '重置为演示数据',
      message:
          '将清空当前数据并重新写入 3 个班级、28 名学生、5 门课程、3 次考试的演示数据。\n'
          '确认后会先自动留存安全备份；备份失败则取消重置。',
      confirmText: '备份并重置',
      danger: true,
      icon: Icons.settings_backup_restore_rounded,
    );
    if (!ok) return;
    try {
      final safetyPath = await provider.createBackup();
      await provider.resetDemoData();
      messenger.showSnackBar(
        SnackBar(
          content: Text('已重置为演示数据\n重置前安全备份：$safetyPath'),
          duration: const Duration(seconds: 8),
        ),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('重置失败：$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<StudentProvider>();
    final scheme = Theme.of(context).colorScheme;
    final stats = provider.stats;
    if (stats.total == 0) {
      return _buildEmptyState(context, provider, scheme);
    }
    final examHistory = provider.classExamHistory;

    return SingleChildScrollView(
      padding: context.pagePadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              const header = SectionHeader(
                title: '班级成绩总体统计',
                subtitle: '统计口径：当前考试各科平均分，全体学生等权',
                icon: Icons.analytics_outlined,
              );
              final pill = Pill(
                label: '${provider.currentExam?.name ?? ''} · ${stats.total} 人',
                color: scheme.primary,
                icon: Icons.event_available_rounded,
              );
              if (constraints.maxWidth < 640) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [header, const SizedBox(height: 8), pill],
                );
              }
              return Row(
                children: [
                  const Expanded(child: header),
                  const SizedBox(width: 12),
                  pill,
                ],
              );
            },
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, constraints) {
              final items = [
                _MiniStat(
                  label: '班级平均分',
                  value: stats.average.toStringAsFixed(2),
                  icon: Icons.functions_rounded,
                  color: scheme.primary,
                ),
                _MiniStat(
                  label: '中位数',
                  value: stats.median.toStringAsFixed(2),
                  icon: Icons.drag_indicator_rounded,
                  color: const Color(0xFF6A4C93),
                ),
                _MiniStat(
                  label: '标准差',
                  value: stats.stdDev.toStringAsFixed(2),
                  icon: Icons.stacked_line_chart_rounded,
                  color: const Color(0xFF1565C0),
                ),
                _MiniStat(
                  label: '最高分',
                  value: stats.highest.toStringAsFixed(2),
                  icon: Icons.arrow_upward_rounded,
                  color: const Color(0xFF2E7D32),
                ),
                _MiniStat(
                  label: '最低分',
                  value: stats.lowest.toStringAsFixed(2),
                  icon: Icons.arrow_downward_rounded,
                  color: const Color(0xFFC62828),
                ),
                _MiniStat(
                  label: '及格率',
                  value: '${stats.passRate.toStringAsFixed(1)}%',
                  icon: Icons.verified_outlined,
                  color: const Color(0xFF00A98F),
                ),
              ];
              final perRow = constraints.maxWidth > 1080
                  ? 6
                  : constraints.maxWidth > 700
                  ? 3
                  : 2;
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final item in items)
                    SizedBox(
                      width:
                          (constraints.maxWidth - 12 * (perRow - 1)) / perRow,
                      child: item,
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 18),
          LayoutBuilder(
            builder: (context, constraints) {
              final trendCard = AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SectionHeader(
                      title: '班级历次考试平均分',
                      subtitle: '只统计当前考试及以前场次，按考试先后比较班级整体水平',
                      icon: Icons.timeline_rounded,
                    ),
                    const SizedBox(height: 8),
                    if (examHistory.length >= 2)
                      LineChart(
                        points: [
                          for (final item in examHistory)
                            ChartPoint(
                              label: item.exam.name,
                              value: item.average,
                            ),
                        ],
                        height: 210,
                      )
                    else
                      const SizedBox(
                        height: 120,
                        child: EmptyState(
                          icon: Icons.timeline_rounded,
                          title: '数据不足，至少两次考试才能预测',
                          message: '请切换包含更多历史场次的考试，或录入新的考试成绩',
                          compact: true,
                        ),
                      ),
                  ],
                ),
              );
              final distributionCard = AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SectionHeader(
                      title: '分数段人数分布',
                      subtitle: '横轴为平均分区间，纵轴为人数',
                      icon: Icons.bar_chart_rounded,
                    ),
                    const SizedBox(height: 8),
                    BarChart(
                      bars: [
                        for (final band in AnalyticsService.scoreBands(
                          provider.passingLine,
                        ))
                          ChartBar(
                            label: band.label,
                            value: (stats.distribution[band.label] ?? 0)
                                .toDouble(),
                            color: scoreBandColor(band.kind),
                          ),
                      ],
                      height: 210,
                    ),
                  ],
                ),
              );
              if (constraints.maxWidth < 900) {
                return Column(
                  children: [
                    trendCard,
                    const SizedBox(height: 16),
                    distributionCard,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: trendCard),
                  const SizedBox(width: 16),
                  Expanded(flex: 2, child: distributionCard),
                ],
              );
            },
          ),
          const SizedBox(height: 18),
          _CourseTableCard(
            courseStats: provider.courseStats,
            passingLine: provider.passingLine,
          ),
          const SizedBox(height: 18),
          LayoutBuilder(
            builder: (context, constraints) {
              final ranked = provider.analyses;
              final top = ranked.take(5).toList();
              final bottom = ranked.reversed.take(5).toList().reversed.toList();
              final topCard = _RankingCard(
                title: '成绩优秀榜',
                subtitle: '按平均分排名前 5 名',
                icon: Icons.emoji_events_rounded,
                color: const Color(0xFF7C5CE5),
                items: top,
              );
              final bottomCard = _RankingCard(
                title: '待提升名单',
                subtitle: '按平均分排名后 5 名，建议重点关注',
                icon: Icons.trending_down_rounded,
                color: const Color(0xFFD6336C),
                items: bottom,
              );
              if (constraints.maxWidth < 900) {
                return Column(
                  children: [topCard, const SizedBox(height: 16), bottomCard],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: topCard),
                  const SizedBox(width: 16),
                  Expanded(child: bottomCard),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          Text(
            '说明：平均分为各科成绩的算术平均；标准差反映班级内部差距，值越大说明两极分化越明显。',
            style: TextStyle(fontSize: 10.5, color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(
    BuildContext context,
    StudentProvider provider,
    ColorScheme scheme,
  ) {
    final noStudents = provider.students.isEmpty;
    return SingleChildScrollView(
      padding: context.pagePadding,
      child: AppCard(
        padding: EdgeInsets.symmetric(
          horizontal: context.isCompactLayout ? 16 : 32,
          vertical: context.isCompactLayout ? 26 : 46,
        ),
        child: EmptyState(
          icon: noStudents
              ? Icons.query_stats_outlined
              : Icons.event_busy_outlined,
          title: noStudents ? '暂无可分析的成绩数据' : '本次考试暂无成绩',
          message: noStudents
              ? '新增学生并录入成绩后，这里会自动生成班级统计、分数段分布与课程对比。'
              : '当前考试场次（${provider.currentExam?.name ?? '—'}）下没有成绩记录，\n可切换考试、新增学生或重置演示数据。',
          action: Wrap(
            spacing: 10,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              FilledButton.icon(
                onPressed: onAdd,
                icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                label: const Text('新增学生'),
              ),
              OutlinedButton.icon(
                onPressed: () => _resetDemoData(context),
                icon: const Icon(
                  Icons.settings_backup_restore_rounded,
                  size: 17,
                ),
                label: const Text('重置演示数据'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          color.withValues(alpha: 0.075),
          color.withValues(alpha: 0.012),
        ],
      ),
      borderSide: BorderSide(color: color.withValues(alpha: 0.13)),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: color.withValues(alpha: 0.10)),
            ),
            child: Icon(icon, size: 16, color: color),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 10,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: color,
                    letterSpacing: -0.2,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CourseTableCard extends StatelessWidget {
  const _CourseTableCard({
    required this.courseStats,
    required this.passingLine,
  });

  final List<CourseStat> courseStats;
  final double passingLine;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final sorted = [...courseStats]
      ..sort((a, b) => a.average.compareTo(b.average));
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeader(
            title: '课程维度对比',
            subtitle: '按平均分升序排列，便于识别薄弱课程；及格率按当前及格线计算',
            icon: Icons.table_chart_rounded,
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              // 窄屏：课程对比改为卡片列表，避免固定列宽表格横向溢出
              if (constraints.maxWidth < 780) {
                return Column(
                  children: [
                    for (var i = 0; i < sorted.length; i++) ...[
                      if (i > 0) const SizedBox(height: 10),
                      _courseCard(context, sorted[i], i),
                    ],
                  ],
                );
              }
              return Container(
                decoration: BoxDecoration(
                  border: Border.all(
                    color: scheme.outlineVariant.withValues(alpha: 0.6),
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerHighest.withValues(
                          alpha: 0.4,
                        ),
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(12),
                        ),
                      ),
                      child: Row(
                        children: [
                          _cell(context, '课程', flex: 3, bold: true),
                          _cell(
                            context,
                            '学分',
                            width: 54,
                            bold: true,
                            center: true,
                          ),
                          _cell(
                            context,
                            '平均分',
                            width: 74,
                            bold: true,
                            center: true,
                          ),
                          _cell(
                            context,
                            '最高',
                            width: 66,
                            bold: true,
                            center: true,
                          ),
                          _cell(
                            context,
                            '最低',
                            width: 66,
                            bold: true,
                            center: true,
                          ),
                          _cell(
                            context,
                            '标准差',
                            width: 70,
                            bold: true,
                            center: true,
                          ),
                          _cell(context, '及格率', width: 132, bold: true),
                          _cell(
                            context,
                            '均分排名',
                            width: 118,
                            bold: true,
                            end: true,
                          ),
                        ],
                      ),
                    ),
                    for (var i = 0; i < sorted.length; i++) ...[
                      if (i > 0)
                        Divider(
                          height: 1,
                          color: scheme.outlineVariant.withValues(alpha: 0.4),
                        ),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            _cellWithBar(context, sorted[i]),
                            _cell(
                              context,
                              sorted[i].course.credit.toStringAsFixed(1),
                              width: 54,
                              center: true,
                            ),
                            _cell(
                              context,
                              sorted[i].average.toStringAsFixed(2),
                              width: 74,
                              center: true,
                              bold: true,
                            ),
                            _cell(
                              context,
                              sorted[i].highest.toStringAsFixed(1),
                              width: 66,
                              center: true,
                            ),
                            SizedBox(
                              width: 66,
                              child: Text(
                                sorted[i].lowest.toStringAsFixed(1),
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: sorted[i].lowest < passingLine
                                      ? const Color(0xFFC62828)
                                      : scheme.onSurface,
                                ),
                              ),
                            ),
                            _cell(
                              context,
                              sorted[i].stdDev.toStringAsFixed(2),
                              width: 70,
                              center: true,
                            ),
                            SizedBox(
                              width: 132,
                              child: Row(
                                children: [
                                  Expanded(
                                    child: ProgressBar(
                                      value: sorted[i].passRate / 100,
                                      height: 6,
                                      color: sorted[i].passRate >= 90
                                          ? const Color(0xFF2E7D32)
                                          : sorted[i].passRate >= 75
                                          ? const Color(0xFFF9A825)
                                          : const Color(0xFFC62828),
                                    ),
                                  ),
                                  const SizedBox(width: 7),
                                  SizedBox(
                                    width: 38,
                                    child: Text(
                                      '${sorted[i].passRate.toStringAsFixed(0)}%',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(
                              width: 118,
                              child: Text(
                                '第 ${i + 1} / ${sorted.length} 名',
                                textAlign: TextAlign.end,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(
                Icons.lightbulb_outline_rounded,
                size: 14,
                color: scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  sorted.isEmpty
                      ? '暂无课程数据'
                      : '${sorted.first.course.name}平均分最低（${sorted.first.average.toStringAsFixed(1)}），'
                            '及格率 ${sorted.first.passRate.toStringAsFixed(0)}%；'
                            '${sorted.last.course.name}表现最好（${sorted.last.average.toStringAsFixed(1)}）。',
                  style: TextStyle(
                    fontSize: 11,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// 窄屏课程卡片：课程名 + 关键指标 + 及格率进度条。
  ///
  /// [index] 为按平均分升序排序后的位置（0 表示最薄弱课程）。
  Widget _courseCard(BuildContext context, CourseStat stat, int index) {
    final scheme = Theme.of(context).colorScheme;
    final color = stat.average >= 85
        ? const Color(0xFF2E7D32)
        : stat.average >= 75
        ? scheme.primary
        : const Color(0xFFE8590C);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 11, 12, 12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 4,
                height: 18,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  stat.course.name,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(
                '学分 ${stat.course.credit.toStringAsFixed(1)}',
                style: TextStyle(
                  fontSize: 10.5,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          Wrap(
            spacing: 7,
            runSpacing: 6,
            children: [
              _metricChip(
                context,
                '平均分',
                stat.average.toStringAsFixed(2),
                color,
              ),
              _metricChip(
                context,
                '最高',
                stat.highest.toStringAsFixed(1),
                scheme.onSurface,
              ),
              _metricChip(
                context,
                '最低',
                stat.lowest.toStringAsFixed(1),
                stat.lowest < passingLine
                    ? const Color(0xFFC62828)
                    : scheme.onSurface,
              ),
              _metricChip(
                context,
                '标准差',
                stat.stdDev.toStringAsFixed(2),
                scheme.onSurface,
              ),
            ],
          ),
          const SizedBox(height: 9),
          Row(
            children: [
              Text(
                '及格率',
                style: TextStyle(fontSize: 10, color: scheme.onSurfaceVariant),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: ProgressBar(
                  value: stat.passRate / 100,
                  height: 6,
                  color: stat.passRate >= 90
                      ? const Color(0xFF2E7D32)
                      : stat.passRate >= 75
                      ? const Color(0xFFF9A825)
                      : const Color(0xFFC62828),
                ),
              ),
              const SizedBox(width: 7),
              Text(
                '${stat.passRate.toStringAsFixed(0)}%',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '均分第 ${index + 1} 低',
                style: TextStyle(fontSize: 9.5, color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _metricChip(
    BuildContext context,
    String label,
    String value,
    Color color,
  ) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 9.5, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(width: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _cellWithBar(BuildContext context, CourseStat stat) {
    return Expanded(
      flex: 3,
      child: Row(
        children: [
          Container(
            width: 3.5,
            height: 26,
            decoration: BoxDecoration(
              color: stat.average >= 85
                  ? const Color(0xFF2E7D32)
                  : stat.average >= 75
                  ? Theme.of(context).colorScheme.primary
                  : const Color(0xFFE8590C),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            stat.course.name,
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  Widget _cell(
    BuildContext context,
    String text, {
    int? flex,
    double? width,
    bool center = false,
    bool end = false,
    bool bold = false,
  }) {
    final child = Text(
      text,
      textAlign: center
          ? TextAlign.center
          : (end ? TextAlign.end : TextAlign.start),
      style: TextStyle(
        fontSize: 11.5,
        fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    );
    if (flex != null) return Expanded(flex: flex, child: child);
    return SizedBox(width: width, child: child);
  }
}

class _RankingCard extends StatelessWidget {
  const _RankingCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.items,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final List<StudentAnalysis> items;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(title: title, subtitle: subtitle, icon: icon),
          const SizedBox(height: 10),
          if (items.isEmpty)
            const EmptyState(title: '暂无数据', compact: true)
          else
            for (final item in items)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: [
                    SizedBox(
                      width: 22,
                      child: Text(
                        '${item.rank}',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: color,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    SizedBox(
                      width: 62,
                      child: Text(
                        item.student.name,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Expanded(
                      child: ProgressBar(
                        value: item.average / 100,
                        height: 6,
                        color: color,
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 40,
                      child: Text(
                        item.average.toStringAsFixed(1),
                        textAlign: TextAlign.right,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    GradeBadge(grade: item.grade, size: 21),
                  ],
                ),
              ),
          const SizedBox(height: 4),
          Text(
            items.isEmpty ? '' : '说明：榜单依据当前考试的算术平均分生成，同分按学号排序。',
            style: TextStyle(fontSize: 10, color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
