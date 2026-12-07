import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_info.dart';
import '../../core/app_theme.dart';
import '../../core/plain_language.dart';
import '../../models/analysis.dart';
import '../../providers/student_provider.dart';
import '../../services/analytics_service.dart';
import '../dialogs/confirm_dialog.dart';
import '../widgets/charts.dart';
import '../widgets/common.dart';
import '../responsive.dart';

/// 数据概览页：班级整体指标、分数段分布、课程对比、预警摘要与智能洞察。
class DashboardPage extends StatelessWidget {
  const DashboardPage({
    super.key,
    required this.onNavigate,
    required this.onOpenStudent,
    this.onAdd,
    this.scrollController,
  });

  final void Function(int index) onNavigate;
  final void Function({StudentFilter? filter, String? query}) onOpenStudent;

  /// 空态主按钮：直接打开新增学生表单；未传入时退回学生管理页。
  final VoidCallback? onAdd;
  final ScrollController? scrollController;

  Future<void> _resetDemoData(BuildContext context) async {
    final provider = context.read<StudentProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showConfirmDialog(
      context,
      title: '重置为演示数据',
      message: '将清空当前数据并重新写入 3 个班级、28 名学生、5 门课程、3 次考试的演示数据。是否继续？',
      confirmText: '重置',
      danger: true,
      icon: Icons.settings_backup_restore_rounded,
    );
    if (!ok) return;
    try {
      await provider.resetDemoData();
      messenger.showSnackBar(const SnackBar(content: Text('已重置为演示数据')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('重置失败：$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<StudentProvider>();
    final stats = provider.stats;
    final scheme = Theme.of(context).colorScheme;
    if (stats.total == 0) {
      return _buildEmptyState(context, provider, scheme);
    }
    final classAverages = provider.classExamAverages;
    final classTrend = AnalyticsService.trendOf(classAverages);
    final previousAverage = classAverages.length >= 2
        ? classAverages[classAverages.length - 2]
        : stats.average;
    final delta = stats.average - previousAverage;
    final sortedCourses = [...provider.courseStats]
      ..sort((a, b) => a.average.compareTo(b.average));
    final weakestCourse = sortedCourses.isEmpty ? null : sortedCourses.first;
    final strongestCourse = sortedCourses.isEmpty ? null : sortedCourses.last;
    final compact = context.isCompactLayout;
    final veryNarrow = MediaQuery.sizeOf(context).width < 420;

    return SingleChildScrollView(
      controller: scrollController,
      padding: context.pagePadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _HeroBanner(
            stats: stats,
            registeredCount: provider.students.length,
            className: provider.selectedClassName,
            trend: classTrend,
            examName: provider.currentExam?.name ?? '',
            delta: delta,
            onAdd: onAdd ?? () => onOpenStudent(),
            onAi: () => onNavigate(3),
          ),
          SizedBox(height: compact ? 14 : 18),
          LayoutBuilder(
            builder: (context, constraints) {
              final tiles = [
                StatTile(
                  label: '在册学生',
                  value: '${provider.students.length}',
                  suffix: '人',
                  icon: Icons.groups_2_outlined,
                  color: scheme.primary,
                  highlight: true,
                  progress: provider.students.isEmpty
                      ? 0
                      : (stats.total / provider.students.length).clamp(
                          0.0,
                          1.0,
                        ),
                  footer: Text(
                    veryNarrow
                        ? '${stats.total} 人有成绩 · ${provider.courses.length} 门课'
                        : '本次考试 ${stats.total} 人有成绩 · ${provider.courses.length} 门课程',
                    style: TextStyle(
                      fontSize: 10.5,
                      color: scheme.onSurfaceVariant,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                StatTile(
                  label: '班级平均分',
                  value: stats.average.toStringAsFixed(2),
                  icon: Icons.functions_rounded,
                  color: const Color(0xFF6A4C93),
                  progress: (stats.average / 100).clamp(0.0, 1.0),
                  footer: Row(
                    children: [
                      Icon(
                        delta >= 0
                            ? Icons.arrow_upward_rounded
                            : Icons.arrow_downward_rounded,
                        size: 12,
                        color: delta >= 0
                            ? const Color(0xFF2E7D32)
                            : const Color(0xFFC62828),
                      ),
                      const SizedBox(width: 2),
                      Expanded(
                        child: Text(
                          '较上次 ${delta >= 0 ? '+' : ''}${delta.toStringAsFixed(2)}',
                          style: TextStyle(
                            fontSize: 10.5,
                            color: delta >= 0
                                ? const Color(0xFF2E7D32)
                                : const Color(0xFFC62828),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                StatTile(
                  label: '及格率',
                  value: stats.passRate.toStringAsFixed(1),
                  suffix: '%',
                  icon: Icons.verified_outlined,
                  color: const Color(0xFF00A98F),
                  progress: (stats.passRate / 100).clamp(0.0, 1.0),
                  footer: Text(
                    '${stats.passCount} 人及格 · 及格线 ${provider.passingLine.toStringAsFixed(0)} 分',
                    style: TextStyle(
                      fontSize: 10.5,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                StatTile(
                  label: '优秀率（A）',
                  value: stats.excellentRate.toStringAsFixed(1),
                  suffix: '%',
                  icon: Icons.workspace_premium_outlined,
                  color: const Color(0xFFE8A33D),
                  progress: (stats.excellentRate / 100).clamp(0.0, 1.0),
                  footer: Text(
                    '${stats.excellentCount} 人达到 90 分以上',
                    style: TextStyle(
                      fontSize: 10.5,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ];
              // 桌面 4 列 → 平板/手机 2 列 → 超窄屏 1 列。
              // 这里用「单卡最小宽度」判断，而不是固定屏宽阈值：
              // 网格拿到的是去掉左右内边距后的内容宽度，密度不同的机型
              // （384dp / 411dp）会正好落在阈值两侧，导致同样的视觉宽度
              // 一个单列、一个双列。
              const minTileWidth = 160.0;
              final columns = constraints.maxWidth >= 880
                  ? 4
                  : constraints.maxWidth >= minTileWidth * 2 + 14
                  ? 2
                  : 1;
              const spacing = 14.0;
              final itemWidth =
                  (constraints.maxWidth - spacing * (columns - 1)) / columns;
              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: [
                  for (final tile in tiles)
                    SizedBox(width: itemWidth, child: tile),
                ],
              );
            },
          ),
          SizedBox(height: compact ? 14 : 18),
          LayoutBuilder(
            builder: (context, constraints) {
              final row1Wide = constraints.maxWidth > 900;
              final gridWide = constraints.maxWidth > 980;
              final distributionCard = _DistributionCard(
                stats: stats,
                passingLine: provider.passingLine,
              );
              final gradeCard = _GradeCard(stats: stats, fillHeight: row1Wide);
              final courseCard = _CourseOverviewCard(
                onTap: () => onNavigate(2),
                strongest: strongestCourse,
                weakest: weakestCourse,
              );
              final riskCard = _RiskCard(
                onTap: () => onNavigate(3),
                onOpenStudent: onOpenStudent,
              );
              if (gridWide) {
                // 四张卡组成一个 2×2 栅格：两行各自等高，行间与列间都留 16dp。
                // 每行左卡是较高的卡（成绩分布 / 课程列表），右卡 fill 到同高。
                return _equalHeightGrid(
                  topLeft: distributionCard,
                  topRight: gradeCard,
                  bottomLeft: courseCard,
                  bottomRight: riskCard,
                );
              }
              if (row1Wide) {
                return Column(
                  children: [
                    _equalHeightRow(left: distributionCard, right: gradeCard),
                    const SizedBox(height: 16),
                    courseCard,
                    const SizedBox(height: 16),
                    riskCard,
                  ],
                );
              }
              return Column(
                children: [
                  distributionCard,
                  const SizedBox(height: 16),
                  gradeCard,
                  const SizedBox(height: 18),
                  courseCard,
                  const SizedBox(height: 16),
                  riskCard,
                ],
              );
            },
          ),
          SizedBox(height: compact ? 16 : 20),
          const _ClassCompareCard(),
          SizedBox(height: compact ? 14 : 18),
          _InsightRow(onNavigate: onNavigate),
          const SizedBox(height: 10),
          Center(
            child: Text(
              '${AppInfo.appName} v${AppInfo.version} · 数据存储于本地 SQLite 数据库',
              style: TextStyle(
                fontSize: 10,
                color: scheme.onSurfaceVariant.withValues(alpha: 0.7),
              ),
              textAlign: TextAlign.center,
            ),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppCard(
            padding: EdgeInsets.symmetric(
              horizontal: context.isCompactLayout ? 16 : 32,
              vertical: context.isCompactLayout ? 26 : 46,
            ),
            child: EmptyState(
              icon: noStudents
                  ? Icons.groups_2_outlined
                  : Icons.event_busy_outlined,
              title: noStudents ? '还没有学生数据' : '本次考试暂无成绩',
              message: noStudents
                  ? '新增第一位学生后，系统会自动生成班级统计、趋势预测与学业预警。\n也可以重置演示数据，快速体验完整功能。'
                  : '当前考试场次（${provider.currentExam?.name ?? '—'}）下还没有成绩记录。\n可以切换考试场次、新增学生，或重置演示数据。',
              action: Wrap(
                spacing: 10,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  FilledButton.icon(
                    onPressed: onAdd ?? () => onOpenStudent(),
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
                  if (!noStudents)
                    TextButton.icon(
                      onPressed: () => onNavigate(1),
                      icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                      label: const Text('前往学生管理'),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Center(
            child: Text(
              '当前口径：${provider.currentExam?.name ?? '—'} · 及格线 ${provider.passingLine.toStringAsFixed(0)} 分',
              style: TextStyle(fontSize: 10.5, color: scheme.onSurfaceVariant),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }

  /// 同一行的两张卡等高：单行 [Table] + [TableCellVerticalAlignment.fill]。
  ///
  /// 为什么不用 [IntrinsicHeight]：卡片内部有 [LayoutBuilder] / 自绘图表，
  /// 计算 intrinsic 尺寸会抛异常；[Table] 先按列宽测量、再用行高填充，
  /// 既能让矮卡背景撑高，也不会破坏内部布局。
  Widget _equalHeightRow({
    required Widget left,
    required Widget right,
    int leftFlex = 3,
    int rightFlex = 2,
  }) {
    return Table(
      columnWidths: <int, TableColumnWidth>{
        0: FlexColumnWidth(leftFlex.toDouble()),
        1: const FixedColumnWidth(16),
        2: FlexColumnWidth(rightFlex.toDouble()),
      },
      children: [_equalHeightRowData(left: left, right: right)],
    );
  }

  /// 2×2 栅格：同一个 [Table] 里的两行卡片，列宽完全共用，
  /// 两行各自等高，中间用 16dp 空行做行间距。这样四张卡的外框
  /// 共用同一组左右边界，上一行的底边和下一行的顶边也各自齐平。
  Widget _equalHeightGrid({
    required Widget topLeft,
    required Widget topRight,
    required Widget bottomLeft,
    required Widget bottomRight,
  }) {
    return Table(
      columnWidths: const <int, TableColumnWidth>{
        0: FlexColumnWidth(3.0),
        1: FixedColumnWidth(16),
        2: FlexColumnWidth(2.0),
      },
      children: [
        _equalHeightRowData(left: topLeft, right: topRight),
        TableRow(
          children: const [
            TableCell(child: SizedBox(height: 16)),
            TableCell(child: SizedBox.shrink()),
            TableCell(child: SizedBox.shrink()),
          ],
        ),
        _equalHeightRowData(left: bottomLeft, right: bottomRight),
      ],
    );
  }

  TableRow _equalHeightRowData({required Widget left, required Widget right}) {
    return TableRow(
      children: [
        // 左卡是两行中更高的那张（分数段图 / 课程列表），由它决定行高；
        // 右卡 fill 到同一高度。这样 Table 才能先量出非零行高。
        TableCell(
          verticalAlignment: TableCellVerticalAlignment.top,
          child: left,
        ),
        const TableCell(child: SizedBox.shrink()),
        TableCell(
          verticalAlignment: TableCellVerticalAlignment.fill,
          child: right,
        ),
      ],
    );
  }
}

/// 顶部品牌横幅：左侧叙事与操作，右侧本次考试关键指标。
///
/// 设计要点：
/// - 深靛蓝 → 青绿的横向渐变建立页面记忆点；
/// - 半透明数据面板让「平均分 / 预测」成为视觉焦点，而非再堆一排数字；
/// - 窄屏时数据面板自然下沉，操作按钮换行，保持 360dp 可用。
class _HeroBanner extends StatelessWidget {
  const _HeroBanner({
    required this.stats,
    required this.registeredCount,
    required this.className,
    required this.trend,
    required this.examName,
    required this.delta,
    required this.onAdd,
    required this.onAi,
  });

  final ClassStats stats;
  final int registeredCount;
  final String className;
  final TrendInfo trend;
  final String examName;
  final double delta;
  final VoidCallback onAdd;
  final VoidCallback onAi;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = context.palette;
    final isDark = palette.isDark;
    final titleColor = isDark ? Colors.white : scheme.onSurface;
    final bodyColor = isDark
        ? Colors.white.withValues(alpha: 0.74)
        : scheme.onSurfaceVariant;
    final panelColor = isDark
        ? Colors.white.withValues(alpha: 0.105)
        : Colors.white.withValues(alpha: 0.92);
    final panelBorder = isDark
        ? Colors.white.withValues(alpha: 0.16)
        : Colors.white;
    final chipColor = isDark
        ? Colors.white.withValues(alpha: 0.14)
        : Colors.white.withValues(alpha: 0.78);
    final chipBorder = isDark
        ? Colors.white.withValues(alpha: 0.14)
        : Colors.white.withValues(alpha: 0.96);
    final dotColor = isDark ? const Color(0xFF7DF1DF) : scheme.secondary;
    final dividerColor = isDark
        ? Colors.white.withValues(alpha: 0.13)
        : scheme.primary.withValues(alpha: 0.11);
    final secondaryBorder = isDark
        ? Colors.white.withValues(alpha: 0.36)
        : scheme.outlineVariant;

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 760;
        final veryNarrow = constraints.maxWidth < 420;

        final eyebrow = Wrap(
          spacing: 8,
          runSpacing: 7,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: chipColor,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: chipBorder),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: dotColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    className,
                    style: TextStyle(
                      fontSize: 10,
                      color: titleColor,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.2,
                    ),
                  ),
                ],
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.event_note_rounded,
                  size: 13,
                  color: bodyColor.withValues(alpha: 0.82),
                ),
                const SizedBox(width: 4),
                Text(
                  examName,
                  style: TextStyle(
                    fontSize: 10.5,
                    color: bodyColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
        );

        final textBlock = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            eyebrow,
            const SizedBox(height: 15),
            Text(
              '把每一次成绩，\n变成看得见的成长',
              style: TextStyle(
                fontSize: compact ? 22 : 30,
                fontWeight: FontWeight.w800,
                color: titleColor,
                letterSpacing: compact ? -0.3 : -0.9,
                height: 1.25,
              ),
            ),
            const SizedBox(height: 9),
            Text(
              '在册 $registeredCount 人 · 本次考试 ${stats.total} 人有成绩 · '
              '覆盖 ${stats.passCount} 人及格 · 数据实时保存在本机',
              style: TextStyle(
                fontSize: compact ? 10.5 : 11.5,
                color: bodyColor,
                height: 1.6,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 18),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                PressScale(
                  child: FilledButton.icon(
                    onPressed: onAdd,
                    style: FilledButton.styleFrom(
                      backgroundColor: isDark ? Colors.white : scheme.primary,
                      foregroundColor: isDark ? palette.ink : Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 17,
                        vertical: 13,
                      ),
                    ),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('新增学生'),
                  ),
                ),
                PressScale(
                  child: OutlinedButton.icon(
                    onPressed: onAi,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: titleColor,
                      side: BorderSide(color: secondaryBorder),
                      backgroundColor: isDark
                          ? Colors.white.withValues(alpha: 0.07)
                          : Colors.white.withValues(alpha: 0.54),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 15,
                        vertical: 13,
                      ),
                    ),
                    icon: Icon(
                      Icons.auto_awesome_rounded,
                      size: 16,
                      color: isDark ? titleColor : scheme.primary,
                    ),
                    label: const Text('智能分析'),
                  ),
                ),
              ],
            ),
          ],
        );

        final dataPanel = Container(
          padding: EdgeInsets.all(compact ? 15 : 17),
          decoration: BoxDecoration(
            color: panelColor,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: panelBorder),
            boxShadow: isDark
                ? null
                : [
                    BoxShadow(
                      color: palette.heroPanelShadow.withValues(alpha: 0.12),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                    ),
                  ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    '本次考试概览',
                    style: TextStyle(
                      fontSize: 9.5,
                      color: bodyColor.withValues(alpha: 0.88),
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1,
                    ),
                  ),
                  const Spacer(),
                  Icon(
                    Icons.insights_rounded,
                    size: 15,
                    color: bodyColor.withValues(alpha: 0.66),
                  ),
                ],
              ),
              const SizedBox(height: 7),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            stats.average.toStringAsFixed(2),
                            style: TextStyle(
                              fontFamily: 'Manrope',
                              fontSize: 37,
                              height: 1,
                              fontWeight: FontWeight.w800,
                              color: isDark ? Colors.white : scheme.primary,
                              letterSpacing: -1.2,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '分',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: bodyColor.withValues(alpha: 0.82),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _heroDelta(context, delta),
                ],
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Container(height: 1, color: dividerColor),
              ),
              Row(
                children: [
                  Expanded(
                    child: _heroMetric(
                      context,
                      '趋势预测',
                      '${trend.predicted.toStringAsFixed(1)} 分',
                      Icons.show_chart_rounded,
                    ),
                  ),
                  Container(width: 1, height: 30, color: dividerColor),
                  const SizedBox(width: 14),
                  Expanded(
                    child: _heroMetric(
                      context,
                      '预测可信度',
                      trendConfidenceLabel(trend.r2),
                      Icons.verified_outlined,
                    ),
                  ),
                ],
              ),
            ],
          ),
        );

        return Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: palette.heroGradient,
              stops: isDark ? null : const [0, 0.42, 0.76, 1],
            ),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.06)
                  : Colors.white.withValues(alpha: 0.92),
            ),
            boxShadow: [
              BoxShadow(
                color: isDark
                    ? palette.heroShadow.withValues(alpha: 0.24)
                    : palette.heroShadow.withValues(alpha: 0.16),
                blurRadius: 36,
                offset: const Offset(0, 16),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: Stack(
              children: [
                Positioned(
                  right: -100,
                  top: -150,
                  child: Container(
                    width: 360,
                    height: 360,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.075)
                            : scheme.primary.withValues(alpha: 0.14),
                        width: 1.2,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  right: -30,
                  top: -70,
                  child: Container(
                    width: 230,
                    height: 230,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.035)
                          : scheme.primary.withValues(alpha: 0.075),
                    ),
                  ),
                ),
                Positioned(
                  left: -90,
                  bottom: -170,
                  child: Container(
                    width: 330,
                    height: 330,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: palette.heroGlow.withValues(
                        alpha: isDark ? 0.10 : 0.10,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  right: 80,
                  bottom: -130,
                  child: Container(
                    width: 260,
                    height: 260,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.05)
                            : scheme.secondary.withValues(alpha: 0.10),
                        width: 1,
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    compact ? 19 : 28,
                    compact ? 20 : 25,
                    compact ? 19 : 24,
                    compact ? 20 : 24,
                  ),
                  child: compact
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            textBlock,
                            if (!veryNarrow) ...[
                              const SizedBox(height: 16),
                              dataPanel,
                            ] else ...[
                              const SizedBox(height: 16),
                              Row(
                                children: [
                                  Expanded(
                                    child: _heroMetric(
                                      context,
                                      '班级平均分',
                                      stats.average.toStringAsFixed(2),
                                      Icons.functions_rounded,
                                    ),
                                  ),
                                  Container(
                                    width: 1,
                                    height: 32,
                                    color: dividerColor,
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: _heroMetric(
                                      context,
                                      '趋势预测',
                                      '${trend.predicted.toStringAsFixed(1)} 分',
                                      Icons.show_chart_rounded,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        )
                      : Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(child: textBlock),
                            const SizedBox(width: 28),
                            SizedBox(width: 284, child: dataPanel),
                          ],
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _heroDelta(BuildContext context, double delta) {
    final palette = context.palette;
    final isDark = palette.isDark;
    final positive = delta >= 0;
    final fg = positive
        ? (isDark ? palette.success : const Color(0xFF0B8068))
        : (isDark ? palette.danger : const Color(0xFFC02E54));
    final bg = positive
        ? (isDark
              ? Colors.white.withValues(alpha: 0.12)
              : palette.success.withValues(alpha: 0.10))
        : (isDark
              ? Colors.white.withValues(alpha: 0.12)
              : palette.danger.withValues(alpha: 0.09));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(7),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            positive
                ? Icons.arrow_upward_rounded
                : Icons.arrow_downward_rounded,
            size: 11,
            color: fg,
          ),
          const SizedBox(width: 2),
          Text(
            '${positive ? '+' : ''}${delta.toStringAsFixed(2)}',
            style: TextStyle(
              fontFamily: 'Manrope',
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }

  Widget _heroMetric(
    BuildContext context,
    String label,
    String value,
    IconData icon,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = context.palette.isDark;
    final labelColor = isDark
        ? Colors.white.withValues(alpha: 0.55)
        : scheme.onSurfaceVariant;
    final valueColor = isDark ? Colors.white : scheme.onSurface;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              icon,
              size: 12,
              color: isDark
                  ? Colors.white.withValues(alpha: 0.48)
                  : scheme.onSurfaceVariant.withValues(alpha: 0.72),
            ),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 8.8,
                  color: labelColor,
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontFamily: 'Manrope',
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: valueColor,
            letterSpacing: -0.2,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}

/// 分数段分布卡片。
class _DistributionCard extends StatelessWidget {
  const _DistributionCard({required this.stats, required this.passingLine});

  final ClassStats stats;
  final double passingLine;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bands = AnalyticsService.scoreBands(passingLine);
    final distribution = stats.distribution;
    final bars = [
      for (final band in bands)
        ChartBar(
          label: band.label,
          value: (distribution[band.label] ?? 0).toDouble(),
          color: scoreBandColor(band.kind),
        ),
    ];
    final maxCount = distribution.values.isEmpty
        ? 0
        : distribution.values.reduce((a, b) => a > b ? a : b);
    final narrow = MediaQuery.sizeOf(context).width < 420;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            title: '成绩分布',
            subtitle: narrow
                ? '当前及格线 ${passingLine.toStringAsFixed(0)} 分'
                : '按学生个人平均分统计；当前及格线 ${passingLine.toStringAsFixed(0)} 分',
            icon: Icons.bar_chart_rounded,
            trailing: narrow
                ? null
                : Pill(
                    label: '平均 ${stats.average.toStringAsFixed(2)}',
                    color: scheme.primary,
                  ),
          ),
          const SizedBox(height: 10),
          BarChart(
            bars: bars,
            height: 196,
            // 最高柱约占绘图区 80%，既留出数值标签的呼吸位，
            // 也不会像旧版那样因为要容纳整根轨道而把柱子压得很矮。
            maxValue: (maxCount * 1.25).toDouble(),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 6,
            children: [
              for (final band in bands)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: scoreBandColor(band.kind),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${band.name} ${band.label}',
                      style: TextStyle(
                        fontSize: 10,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 等级占比环形图。
class _GradeCard extends StatelessWidget {
  const _GradeCard({required this.stats, this.fillHeight = false});

  final ClassStats stats;

  /// 宽屏两列布局中为 true：卡片会被同行 Table 撑到与左侧成绩分布卡同高，
  /// 此时把环形图与底部摘要按 spaceBetween 分布，避免底部留一大块空白。
  final bool fillHeight;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<StudentProvider>();
    final scheme = Theme.of(context).colorScheme;
    final total = stats.total;
    final segments = [
      for (final legend in AppInfo.gradeLegend)
        ChartSegment(
          label: legend.grade,
          // 等级人数按当前及格线实时统计，避免修改及格线后与分数段口径不一致
          value: provider.analyses.where((a) => a.grade == legend.grade).length,
          color: legend.color,
        ),
    ];
    final aCount = segments.firstWhere((s) => s.label == 'A').value;
    final bCount = segments.firstWhere((s) => s.label == 'B').value;
    final aPlusB = aCount + bCount;
    final aPlusBPercent = total == 0 ? 0 : (aPlusB / total * 100).round();

    final chart = _GradeDonut(segments: segments, total: total);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: fillHeight
            ? MainAxisAlignment.spaceBetween
            : MainAxisAlignment.start,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionHeader(
                title: '等级构成',
                subtitle: 'A≥90 · B≥80 · C≥70 · D≥及格线 · F<及格线',
                icon: Icons.donut_large_rounded,
              ),
              const SizedBox(height: 6),
            ],
          ),
          chart,
          if (fillHeight)
            Container(
              margin: const EdgeInsets.only(top: 10),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: scheme.primary.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Icon(Icons.insights_rounded, size: 14, color: scheme.primary),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'A+B 合计 $aPlusB 人 · 占 $aPlusBPercent%',
                      style: TextStyle(
                        fontSize: 10.5,
                        color: scheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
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

/// 等级构成：环形图 + 可交互图例。
///
/// 图例行可悬停/点击：环形图其余扇区降透明度，中心数字切换为该等级人数与占比；
/// 点击环上扇区同样可切换。这样既不增加卡片数量，也让“等级占比”可读、可查。
class _GradeDonut extends StatefulWidget {
  const _GradeDonut({required this.segments, required this.total});

  final List<ChartSegment> segments;
  final int total;

  @override
  State<_GradeDonut> createState() => _GradeDonutState();
}

class _GradeDonutState extends State<_GradeDonut> {
  int? _selected;
  int? _hover;

  int? get _active {
    final index = _hover ?? _selected;
    if (index == null || index < 0 || index >= widget.segments.length) {
      return null;
    }
    return index;
  }

  void _toggle(int index) {
    setState(() => _selected = _selected == index ? null : index);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final active = _active;
    final activeSegment = active == null ? null : widget.segments[active];
    final activePercent = activeSegment == null || widget.total == 0
        ? 0
        : (activeSegment.value / widget.total * 100).round();

    final legend = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < widget.segments.length; i++) _legendRow(scheme, i),
        const SizedBox(height: 4),
        Text(
          '悬停 / 点击等级查看占比',
          style: TextStyle(
            fontSize: 9,
            color: scheme.onSurfaceVariant.withValues(alpha: 0.65),
          ),
        ),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 300;
        final donut = DonutChart(
          segments: widget.segments,
          size: compact ? 132 : 150,
          strokeWidth: compact ? 15 : 16,
          centerValue: activeSegment == null
              ? '${widget.total}'
              : '${activeSegment.value}',
          centerTitle: activeSegment == null
              ? '学生人数'
              : '${activeSegment.label} 级 · $activePercent%',
          selectedIndex: active,
          onSegmentTap: _toggle,
        );
        if (compact) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(child: donut),
              const SizedBox(height: 10),
              legend,
            ],
          );
        }
        return Row(
          children: [
            donut,
            const SizedBox(width: 14),
            Expanded(child: legend),
          ],
        );
      },
    );
  }

  Widget _legendRow(ColorScheme scheme, int index) {
    final segment = widget.segments[index];
    final percent = widget.total == 0
        ? 0
        : (segment.value / widget.total * 100).round();
    final selected = _selected == index;
    final highlighted = _active == index;
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = index),
      onExit: (_) => setState(() => _hover = null),
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _toggle(index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          margin: const EdgeInsets.symmetric(vertical: 1),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          decoration: BoxDecoration(
            color: highlighted
                ? segment.color.withValues(alpha: 0.08)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: selected
                  ? segment.color.withValues(alpha: 0.35)
                  : Colors.transparent,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: segment.color,
                  shape: BoxShape.circle,
                  boxShadow: highlighted
                      ? [
                          BoxShadow(
                            color: segment.color.withValues(alpha: 0.35),
                            blurRadius: 6,
                          ),
                        ]
                      : null,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '${segment.label} 级',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: highlighted ? FontWeight.w600 : FontWeight.w400,
                  color: highlighted
                      ? scheme.onSurface
                      : scheme.onSurfaceVariant,
                ),
              ),
              const Spacer(),
              Text(
                '${segment.value} 人',
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 4),
              SizedBox(
                width: 30,
                child: Text(
                  '$percent%',
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    fontSize: 9.5,
                    color: scheme.onSurfaceVariant.withValues(alpha: 0.85),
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

/// 各课程概览。
class _CourseOverviewCard extends StatelessWidget {
  const _CourseOverviewCard({
    required this.onTap,
    this.strongest,
    this.weakest,
  });

  final VoidCallback onTap;
  final CourseStat? strongest;
  final CourseStat? weakest;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<StudentProvider>();
    final scheme = Theme.of(context).colorScheme;
    final palette = context.palette;
    final warningText = palette.isDark
        ? palette.warning
        : const Color(0xFFB04A0B);
    final stats = [...provider.courseStats]
      ..sort((a, b) => b.average.compareTo(a.average));
    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            title: '各课程平均分',
            subtitle: '点击进入成绩分析，查看课程难度与分数分布',
            icon: Icons.menu_book_rounded,
            trailing: Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 14),
          for (final stat in stats)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                children: [
                  SizedBox(
                    width: 100,
                    child: Text(
                      stat.course.name,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Expanded(
                    child: ProgressBar(
                      value: stat.average / 100,
                      color: stat.average >= 85
                          ? const Color(0xFF7C5CE5)
                          : stat.average >= 75
                          ? const Color(0xFFE8590C)
                          : const Color(0xFFC62828),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 42,
                    child: Text(
                      stat.average.toStringAsFixed(1),
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  SizedBox(
                    width: 46,
                    child: Text(
                      '${stat.passRate.toStringAsFixed(0)}%',
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontSize: 10.5,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (weakest != null && strongest != null)
            Container(
              margin: const EdgeInsets.only(top: 2),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: const Color(0xFFE8590C).withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.flag_circle_outlined,
                    size: 15,
                    color: const Color(0xFFE8590C),
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      '薄弱课程：${weakest!.course.name}（均分 ${weakest!.average.toStringAsFixed(1)}，'
                      '及格率 ${weakest!.passRate.toStringAsFixed(0)}%）；'
                      '优势课程：${strongest!.course.name}（均分 ${strongest!.average.toStringAsFixed(1)}）',
                      style: TextStyle(
                        fontSize: 11,
                        color: warningText,
                        height: 1.5,
                      ),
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

/// 六个班的横向对比卡：放在图表区上方，避免底部只留一张矮预警卡。
class _ClassCompareCard extends StatelessWidget {
  const _ClassCompareCard();

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<StudentProvider>();
    final scheme = Theme.of(context).colorScheme;
    final statsMap = provider.classStatsByName;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            title: '班级对比',
            subtitle: '人工智能 / 软件工程 / 大数据三个专业，点击班级即可切换',
            icon: Icons.compare_arrows_rounded,
            trailing: Pill(
              label: '${provider.classes.length} 个班',
              color: scheme.primary,
            ),
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              // 9 个班时用 3 列 × 3 行，避免 6 列出现“6 + 3”的残缺末行。
              final columns = constraints.maxWidth >= 620 ? 3 : 2;
              const gap = 8.0;
              final width =
                  (constraints.maxWidth - gap * (columns - 1)) / columns;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final item in provider.classes)
                    SizedBox(
                      width: width,
                      child: _ClassCompareTile(
                        name: item.name,
                        stats: statsMap[item.name] ?? ClassStats.empty(),
                        selected: item.name == provider.selectedClassName,
                        onTap: () => provider.selectClass(item.name),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _ClassCompareTile extends StatelessWidget {
  const _ClassCompareTile({
    required this.name,
    required this.stats,
    required this.selected,
    required this.onTap,
  });

  final String name;
  final ClassStats stats;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hasData = stats.total > 0;
    final accent = selected ? scheme.primary : scheme.onSurfaceVariant;
    return Material(
      color: selected
          ? scheme.primary.withValues(alpha: 0.075)
          : scheme.surfaceContainerLow.withValues(alpha: 0.48),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 9, 10, 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected
                  ? scheme.primary.withValues(alpha: 0.28)
                  : scheme.outlineVariant.withValues(alpha: 0.55),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: selected ? scheme.primary : scheme.onSurface,
                      ),
                    ),
                  ),
                  if (selected)
                    Icon(
                      Icons.check_circle_rounded,
                      size: 13,
                      color: scheme.primary,
                    ),
                ],
              ),
              const SizedBox(height: 7),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            hasData ? stats.average.toStringAsFixed(2) : '—',
                            style: TextStyle(
                              fontFamily: 'Manrope',
                              fontSize: 18,
                              height: 1,
                              fontWeight: FontWeight.w800,
                              color: selected
                                  ? scheme.primary
                                  : (hasData ? scheme.onSurface : accent),
                            ),
                          ),
                          const SizedBox(width: 2),
                          Padding(
                            padding: const EdgeInsets.only(bottom: 1),
                            child: Text(
                              '分',
                              style: TextStyle(
                                fontSize: 8.5,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '${stats.total} 人',
                    style: TextStyle(
                      fontSize: 9,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(2),
                child: LinearProgressIndicator(
                  value: hasData ? (stats.average / 100).clamp(0.0, 1.0) : 0,
                  minHeight: 3,
                  backgroundColor: scheme.surfaceContainerHighest.withValues(
                    alpha: 0.65,
                  ),
                  valueColor: AlwaysStoppedAnimation<Color>(
                    selected
                        ? scheme.primary
                        : scheme.primary.withValues(alpha: 0.50),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                hasData ? '及格 ${stats.passRate.toStringAsFixed(0)}%' : '暂无成绩',
                style: TextStyle(fontSize: 8.5, color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 预警摘要卡片。
class _RiskCard extends StatelessWidget {
  const _RiskCard({required this.onTap, required this.onOpenStudent});

  final VoidCallback onTap;
  final void Function({StudentFilter? filter, String? query}) onOpenStudent;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<StudentProvider>();
    final scheme = Theme.of(context).colorScheme;
    final palette = context.palette;
    final allRisky = provider.riskyStudents;
    final wideSummary = MediaQuery.sizeOf(context).width >= 1200;
    // 宽屏等高卡展示 3 人，让摘要、名单与底栏均匀分布；
    // 窄屏同样展示 3 人，超出部分由底栏提示查看完整名单。
    final risky = allRisky.take(3).toList();
    return AppCard(
      onTap: onTap,
      child: LayoutBuilder(
        builder: (context, constraints) {
          // TableCell.fill 会提供有限高度；普通滚动布局的高度则不受限。
          // 只在等高布局中使用 Spacer，避免手机端出现无界高度异常。
          final fillHeight = wideSummary && constraints.maxHeight.isFinite;
          return Column(
            mainAxisSize: fillHeight ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: fillHeight
                ? MainAxisAlignment.spaceBetween
                : MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SectionHeader(
                title: '学业预警',
                subtitle: '综合成绩水平、趋势、不及格占比与最低单科计算风险分',
                icon: Icons.notifications_active_outlined,
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  _riskBadge(
                    '高风险',
                    provider.riskSummary.high,
                    const Color(0xFFD6336C),
                  ),
                  const SizedBox(width: 8),
                  _riskBadge(
                    '中风险',
                    provider.riskSummary.middle,
                    const Color(0xFFE8590C),
                  ),
                  const SizedBox(width: 8),
                  _riskBadge(
                    '低风险',
                    provider.riskSummary.low,
                    const Color(0xFF00A98F),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (risky.isEmpty)
                const EmptyState(
                  icon: Icons.verified_outlined,
                  title: '当前没有需要关注的学生',
                  compact: true,
                )
              else ...[
                for (final item in risky)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 9),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => onOpenStudent(filter: StudentFilter.risk),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Row(
                          children: [
                            Container(
                              width: 26,
                              height: 26,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: palette
                                    .riskColor(item.risk.level)
                                    .withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                item.student.name.substring(0, 1),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: palette.riskColor(item.risk.level),
                                ),
                              ),
                            ),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.student.name,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    item.risk.reasons.isEmpty
                                        ? '暂无明显异常'
                                        : item.risk.reasons.first,
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            RiskChip(
                              level: item.risk.level,
                              score: item.risk.score,
                              compact: true,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                if (fillHeight) const SizedBox(height: 4),
                _riskFooter(
                  context,
                  total: allRisky.length,
                  shown: risky.length,
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _riskFooter(
    BuildContext context, {
    required int total,
    required int shown,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final remaining = (total - shown).clamp(0, total);
    final label = remaining > 0
        ? '其余 $remaining 人 · 查看完整名单'
        : '共 $total 人 · 查看风险详情';
    return Semantics(
      button: true,
      label: '查看完整学业预警名单',
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
          decoration: BoxDecoration(
            color: scheme.primary.withValues(alpha: isDark ? 0.13 : 0.055),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: scheme.primary.withValues(alpha: isDark ? 0.24 : 0.10),
            ),
          ),
          child: Row(
            children: [
              Icon(Icons.groups_2_outlined, size: 16, color: scheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: scheme.primary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.arrow_forward_rounded,
                size: 16,
                color: scheme.primary,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _riskBadge(String label, int count, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.18)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                color: color,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              '$count 人',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 智能洞察入口。
class _InsightRow extends StatelessWidget {
  const _InsightRow({required this.onNavigate});

  final void Function(int index) onNavigate;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<StudentProvider>();
    final scheme = Theme.of(context).colorScheme;
    final trend = AnalyticsService.trendOf(provider.classExamAverages);
    final improved = provider.fastestRising.take(1).toList();
    final risky = provider.riskyStudents.take(1).toList();
    String compactTrend(double slope) {
      if (slope.abs() < 0.05) return '成绩平稳';
      final value = slope.abs().toStringAsFixed(1);
      return slope > 0 ? '每次约提高 $value 分' : '每次约下降 $value 分';
    }

    final cards = <({IconData icon, String title, String desc, Color color})>[
      (
        icon: Icons.show_chart_rounded,
        title: '趋势预测',
        desc: '均分${trend.label}，预计下次 ${trend.predicted.toStringAsFixed(1)} 分',
        color: scheme.primary,
      ),
      (
        icon: Icons.trending_up_rounded,
        title: '进步之星',
        desc: improved.isEmpty
            ? '暂无数据'
            : '${improved.first.student.name} ${compactTrend(improved.first.trend.slope)}，进步明显',
        color: const Color(0xFF00A98F),
      ),
      (
        icon: Icons.health_and_safety_outlined,
        title: '重点跟进',
        desc: risky.isEmpty
            ? '暂无预警学生'
            : '${risky.first.student.name} 风险分 ${risky.first.risk.score.toStringAsFixed(0)}，需优先介入',
        color: const Color(0xFFD6336C),
      ),
    ];

    Widget buildCard(
      ({IconData icon, String title, String desc, Color color}) card,
    ) {
      return AppCard(
        onTap: () => onNavigate(3),
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: card.color.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(card.icon, size: 18, color: card.color),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    card.title,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    card.desc,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.8,
                      height: 1.55,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        // 窄屏改为上下堆叠的单列卡片
        if (constraints.maxWidth < 900) {
          return Column(
            children: [
              for (var i = 0; i < cards.length; i++) ...[
                if (i > 0) const SizedBox(height: 12),
                buildCard(cards[i]),
              ],
            ],
          );
        }
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < cards.length; i++) ...[
                if (i > 0) const SizedBox(width: 14),
                Expanded(child: buildCard(cards[i])),
              ],
            ],
          ),
        );
      },
    );
  }
}
