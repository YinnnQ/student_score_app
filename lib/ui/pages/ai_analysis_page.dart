import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../../core/plain_language.dart';
import '../../models/analysis.dart';
import '../../providers/student_provider.dart';
import '../../services/analytics_service.dart';
import '../dialogs/confirm_dialog.dart';
import '../dialogs/score_detail_dialog.dart';
import '../responsive.dart';
import '../widgets/charts.dart';
import '../widgets/common.dart';

/// 智能分析页：趋势预测、学业预警、短板诊断三个分析模块。
///
/// 窄屏（Android）下：标题区、双栏卡片、明细表格全部改为上下堆叠与卡片列表，
/// 宽屏（Windows）保持原有的双栏排版。
class AiAnalysisPage extends StatefulWidget {
  const AiAnalysisPage({super.key, this.onAdd});

  /// 空态主按钮：直接打开新增学生表单。
  final VoidCallback? onAdd;

  @override
  State<AiAnalysisPage> createState() => AiAnalysisPageState();
}

class AiAnalysisPageState extends State<AiAnalysisPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  /// 三个分析页首次进入时才构建；TabBar 本身始终保留，外观不变。
  final Set<int> _visitedTabs = <int>{0};

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this)
      ..addListener(_handleTabChanged);
    // AI 页首次出现后，在空闲帧预构建另外两个标签：
    // 标签点击时目标页已经存在，不会出现空白帧；AI 页本身仍是懒加载。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _visitedTabs.length == 3) return;
      setState(() => _visitedTabs.addAll(const [1, 2]));
    });
  }

  void _prefetchTab(int index) {
    if (_visitedTabs.contains(index)) return;
    setState(() => _visitedTabs.add(index));
  }

  void _handleTabChanged() {
    final index = _tabController.index;
    if (_visitedTabs.contains(index)) return;
    setState(() => _visitedTabs.add(index));
  }

  @override
  void dispose() {
    _tabController
      ..removeListener(_handleTabChanged)
      ..dispose();
    super.dispose();
  }

  /// 供外部（导航栏、概览页洞察卡片）切换标签页。
  void selectTab(int index) {
    if (index < 0 || index > 2) return;
    _tabController.animateTo(index);
  }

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
    final scheme = Theme.of(context).colorScheme;
    final provider = context.watch<StudentProvider>();
    final compact = context.isCompactLayout;
    if (provider.stats.total == 0) {
      return _buildEmptyState(context, provider, scheme);
    }
    final content = Column(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(
            compact ? 14 : 24,
            compact ? 12 : 18,
            compact ? 14 : 24,
            0,
          ),
          child: Column(
            children: [
              _buildHeader(context, provider, scheme),
              // 与标签页内容的上内边距保持一致（20），卡片之间纵向间距才相等
              const SizedBox(height: 16),
              Container(
                decoration: BoxDecoration(
                  color: Theme.of(context).cardTheme.color,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: scheme.outlineVariant.withValues(alpha: 0.72),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.035),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                padding: const EdgeInsets.all(4),
                child: TabBar(
                  controller: _tabController,
                  // 三个标签始终等分整行，避免窄屏右侧留下大块空白；
                  // 极窄屏由标签内部的 FittedBox 等比缩放。
                  isScrollable: false,
                  tabAlignment: TabAlignment.fill,
                  dividerColor: Colors.transparent,
                  indicatorSize: TabBarIndicatorSize.tab,
                  indicator: BoxDecoration(
                    color: scheme.primary.withValues(alpha: 0.11),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: scheme.primary.withValues(alpha: 0.18),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: scheme.primary.withValues(alpha: 0.06),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  labelColor: scheme.primary,
                  unselectedLabelColor: scheme.onSurfaceVariant,
                  labelStyle: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                  unselectedLabelStyle: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                  labelPadding: EdgeInsets.symmetric(
                    horizontal: compact ? 4 : 0,
                  ),
                  onTap: _prefetchTab,
                  tabs: [
                    Tab(
                      height: 42,
                      child: _tabLabel(
                        Icons.show_chart_rounded,
                        '成绩趋势预测',
                        compact,
                      ),
                    ),
                    Tab(
                      height: 42,
                      child: _tabLabel(
                        Icons.health_and_safety_outlined,
                        '学业预警',
                        compact,
                      ),
                    ),
                    Tab(
                      height: 42,
                      child: _tabLabel(
                        Icons.track_changes_rounded,
                        '短板诊断',
                        compact,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              if (_visitedTabs.contains(0))
                _TrendTab(provider: provider)
              else
                const SizedBox.shrink(),
              if (_visitedTabs.contains(1))
                _RiskTab(provider: provider)
              else
                const SizedBox.shrink(),
              if (_visitedTabs.contains(2))
                _WeaknessTab(provider: provider)
              else
                const SizedBox.shrink(),
            ],
          ),
        ),
      ],
    );
    // 横屏或低高度窗口保留一个可操作的内部工作区，整页可纵向滚动，
    // 不再把固定的页头与标签栏强行塞入不足的可视高度。
    if (MediaQuery.sizeOf(context).height < 520) {
      return SingleChildScrollView(
        child: SizedBox(height: 560, child: content),
      );
    }
    return content;
  }

  Widget _tabLabel(IconData icon, String label, bool compact) {
    if (compact) {
      return FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1));
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [Icon(icon, size: 15), const SizedBox(width: 6), Text(label)],
    );
  }

  Widget _buildEmptyState(
    BuildContext context,
    StudentProvider provider,
    ColorScheme scheme,
  ) {
    final noStudents = provider.students.isEmpty;
    // 左右留白比其它页略窄，让趋势卡更宽，宽高比更好看
    final pagePad = context.pagePadding;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        pagePad.left * 0.7,
        16,
        pagePad.right * 0.7,
        pagePad.bottom,
      ),
      child: AppCard(
        padding: EdgeInsets.symmetric(
          horizontal: context.isCompactLayout ? 16 : 32,
          vertical: context.isCompactLayout ? 26 : 46,
        ),
        child: EmptyState(
          icon: Icons.auto_awesome_outlined,
          title: noStudents ? '暂无智能分析数据' : '本次考试暂无成绩',
          message: noStudents
              ? '录入学生与成绩后，系统会自动给出趋势预测、学业预警与短板诊断。'
              : '当前考试场次（${provider.currentExam?.name ?? '—'}）下没有成绩记录，\n可切换考试、新增学生或重置演示数据。',
          action: Wrap(
            spacing: 10,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              FilledButton.icon(
                onPressed: widget.onAdd,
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

  Widget _buildHeader(
    BuildContext context,
    StudentProvider provider,
    ColorScheme scheme,
  ) {
    final compact = context.isCompactLayout;
    final palette = context.palette;
    final isDark = palette.isDark;
    final titleColor = isDark ? Colors.white : scheme.onSurface;
    final bodyColor = isDark
        ? Colors.white.withValues(alpha: 0.65)
        : scheme.onSurfaceVariant;
    final panelColor = isDark
        ? Colors.white.withValues(alpha: 0.10)
        : Colors.white.withValues(alpha: 0.82);
    final panelBorder = isDark
        ? Colors.white.withValues(alpha: 0.14)
        : Colors.white.withValues(alpha: 0.96);
    final chipColor = isDark
        ? Colors.white.withValues(alpha: 0.11)
        : Colors.white.withValues(alpha: 0.78);
    final warningColor = palette.danger;
    final warningCount =
        provider.riskSummary.high + provider.riskSummary.middle;
    final icon = Container(
      width: compact ? 48 : 54,
      height: compact ? 48 : 54,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: palette.brandGradient,
        ),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.16)
              : Colors.white.withValues(alpha: 0.85),
        ),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: scheme.primary.withValues(alpha: 0.24),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
              ],
      ),
      child: Icon(
        Icons.auto_awesome_rounded,
        color: Colors.white,
        size: compact ? 24 : 27,
      ),
    );
    final texts = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: chipColor,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: isDark
                      ? Colors.transparent
                      : Colors.white.withValues(alpha: 0.92),
                ),
              ),
              child: Text(
                '本地智能分析',
                style: TextStyle(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.74)
                      : scheme.primary.withValues(alpha: 0.82),
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.6,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                '3 个分析角度 · 全本地计算',
                style: TextStyle(
                  fontSize: 10,
                  color: bodyColor.withValues(alpha: 0.84),
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        // 实测校准：胶囊底→标题 与 标题→正文 的墨迹空隙相等
        const SizedBox(height: 5),
        Text(
          '让数据自己说话，让每一次干预更有依据',
          style: TextStyle(
            fontSize: compact ? 17 : 19.5,
            fontWeight: FontWeight.w800,
            color: titleColor,
            letterSpacing: -0.35,
            height: 1.0,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          '看趋势、找风险、补短板，三个角度帮你看懂班级成绩，'
          '全部数据只在本机完成计算。',
          style: TextStyle(
            fontSize: compact ? 10.5 : 11.5,
            color: bodyColor,
            height: 1.2,
          ),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
    final numbers = Container(
      // 外框尺寸不变（左右 18、上下合计 28）；
      // 数字行盒下方比上方多出约 4px 空白，故上 16 / 下 12 补偿，
      // 使看到的四边留白相等。
      padding: EdgeInsets.fromLTRB(
        compact ? 12 : 18,
        compact ? 9 : 15,
        compact ? 12 : 18,
        compact ? 7 : 13,
      ),
      decoration: BoxDecoration(
        color: panelColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: panelBorder),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: palette.heroPanelShadow.withValues(alpha: 0.18),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
      ),
      child: compact
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('预警学生', style: TextStyle(fontSize: 9.5, color: bodyColor)),
                const SizedBox(width: 7),
                Text(
                  '$warningCount',
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: warningColor,
                  ),
                ),
                Text(
                  ' / ${provider.analyses.length}',
                  style: TextStyle(
                    fontSize: 9.5,
                    color: bodyColor.withValues(alpha: 0.60),
                  ),
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(
                  '需要关注',
                  style: TextStyle(
                    fontSize: 9,
                    color: bodyColor,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.4,
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      '$warningCount',
                      style: TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: 30,
                        height: 1,
                        fontWeight: FontWeight.w800,
                        color: warningColor,
                        letterSpacing: -0.6,
                      ),
                    ),
                    Text(
                      ' / ${provider.analyses.length} 人',
                      style: TextStyle(
                        fontSize: 9,
                        color: bodyColor.withValues(alpha: 0.60),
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
          stops: isDark ? null : const [0, 0.40, 0.76, 1],
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.06)
              : Colors.white.withValues(alpha: 0.92),
        ),
        boxShadow: [
          BoxShadow(
            color: palette.heroShadow.withValues(alpha: isDark ? 0.22 : 0.14),
            blurRadius: 28,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(
            right: -60,
            top: -90,
            child: Container(
              width: 220,
              height: 220,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isDark
                    ? Colors.white.withValues(alpha: 0.045)
                    : scheme.primary.withValues(alpha: 0.075),
              ),
            ),
          ),
          Positioned(
            right: 30,
            bottom: -80,
            child: Container(
              width: 150,
              height: 150,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.07)
                      : scheme.secondary.withValues(alpha: 0.20),
                ),
              ),
            ),
          ),
          // 品牌薄雾：与首页 hero、设置页资料卡同一套处理
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      scheme.primary.withValues(alpha: isDark ? 0.16 : 0.075),
                      scheme.secondary.withValues(alpha: isDark ? 0.10 : 0.045),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              compact ? 16 : 24,
              compact ? 16 : 24,
              compact ? 16 : 22,
              compact ? 16 : 24,
            ),
            child: compact
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          icon,
                          const SizedBox(width: 11),
                          Expanded(child: texts),
                        ],
                      ),
                      const SizedBox(height: 12),
                      numbers,
                    ],
                  )
                : Row(
                    children: [
                      icon,
                      const SizedBox(width: 15),
                      Expanded(child: texts),
                      const SizedBox(width: 20),
                      numbers,
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 趋势预测
// ---------------------------------------------------------------------------

class _TrendTab extends StatelessWidget {
  const _TrendTab({required this.provider});

  final StudentProvider provider;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = context.palette;
    final classHistory = provider.classExamHistory;
    final classAverages = classHistory
        .map((item) => item.average)
        .toList(growable: false);
    final classTrend = AnalyticsService.trendOf(classAverages);
    final hasTrendData = classHistory.length >= 2;
    final predictionBand = hasTrendData
        ? AnalyticsService.predictionBand(classAverages)
        : null;
    final ranked = [...provider.analyses]
      ..sort((a, b) => b.trend.slope.compareTo(a.trend.slope));

    final confidenceColor = classTrend.r2 >= 0.85
        ? palette.success
        : (classTrend.r2 >= 0.6 ? palette.gold : scheme.onSurfaceVariant);
    final predictedBlock = _summaryBlock(
      context,
      '下次预计',
      Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Text(
            classTrend.predicted.toStringAsFixed(1),
            style: TextStyle(
              fontSize: 40,
              height: 1.0,
              fontWeight: FontWeight.w800,
              color: scheme.primary,
            ),
          ),
          const SizedBox(width: 3),
          Text(
            '分',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: scheme.onSurface.withValues(alpha: 0.72),
            ),
          ),
        ],
      ),
    );
    // 趋势标签：实色淡底 + 方向色文字，替代原来的灰色描边胶囊
    final trendColor = classTrend.direction > 0
        ? palette.success
        : (classTrend.direction < 0 ? palette.danger : scheme.primary);
    final trendIcon = classTrend.direction > 0
        ? Icons.trending_up_rounded
        : (classTrend.direction < 0
            ? Icons.trending_down_rounded
            : Icons.trending_flat_rounded);
    final trendBlock = _summaryBlock(
      context,
      '趋势',
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: trendColor.withValues(alpha: 0.13),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(trendIcon, size: 15, color: trendColor),
            const SizedBox(width: 5),
            Text(
              classTrend.label,
              style: TextStyle(
                fontSize: 13,
                height: 1.1,
                fontWeight: FontWeight.w700,
                color: trendColor,
              ),
            ),
          ],
        ),
      ),
    );
    final confidenceBlock = _summaryBlock(
      context,
      '可信度',
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.verified_rounded, size: 21, color: confidenceColor),
          const SizedBox(width: 7),
          Text(
            trendConfidenceLabel(classTrend.r2),
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: confidenceColor,
            ),
          ),
        ],
      ),
    );
    final trendCard = AppCard(
      padding: const EdgeInsets.fromLTRB(22, 20, 22, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            title: '班级平均分趋势与预测',
            subtitle: hasTrendData
                ? '最近 ${classHistory.length} 次考试 · 预测只作参考'
                : '数据不足，至少两次考试才能预测',
            icon: Icons.show_chart_rounded,
          ),
          if (hasTrendData) ...[
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.fromLTRB(44, 18, 44, 18),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    scheme.primary.withValues(alpha: 0.085),
                    scheme.secondary.withValues(alpha: 0.035),
                  ],
                ),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: scheme.primary.withValues(alpha: 0.12),
                ),
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  if (constraints.maxWidth < 620) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Center(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: predictedBlock,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Center(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: trendBlock,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Center(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: confidenceBlock,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Icon(
                              Icons.info_outline_rounded,
                              size: 12,
                              color: scheme.onSurfaceVariant.withValues(
                                alpha: 0.72,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                '虚线为预测值，阴影为可能的波动范围 · 参考值，不作为最终成绩',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: scheme.onSurfaceVariant.withValues(
                                    alpha: 0.78,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    );
                  }
                  // 宽屏：三块固定左/中/右，两个 Spacer 等分剩余空间，
                  // 这样「块与块」的两段空隙完全相同，标签也统一顶对齐。
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      predictedBlock,
                      const Spacer(),
                      trendBlock,
                      const Spacer(),
                      confidenceBlock,
                    ],
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (hasTrendData)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: LineChart(
              points: [
                for (final item in classHistory)
                  ChartPoint(label: item.exam.name, value: item.average),
              ],
              height: 240,
                prediction: ChartPrediction(
                  value: classTrend.predicted,
                  low: predictionBand?.low,
                  high: predictionBand?.high,
                ),
              ),
            )
          else
            const SizedBox(
              height: 240,
              child: EmptyState(
                icon: Icons.timeline_rounded,
                title: '数据不足，至少两次考试才能预测',
                message: '当前只能读取到一次考试，完成下一次考试录入后即可查看趋势预测',
                compact: true,
              ),
            ),
          if (hasTrendData) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  size: 13,
                  color: scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    '虚线为预测值，阴影为可能的波动范围 · 参考值，不作为最终成绩。',
                    style: TextStyle(
                      fontSize: 10.5,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
            if (provider.fastestRising.isNotEmpty) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Icon(
                    Icons.check_circle_outline_rounded,
                    size: 15,
                    color: palette.success,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '进步最快：${provider.fastestRising.first.student.name}'
                      '（最近${trendChangeText(provider.fastestRising.first.trend.slope)}）',
                      style: TextStyle(fontSize: 11.5, color: palette.success),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ],
      ),
    );

    return SingleChildScrollView(
      padding: context.pagePadding.copyWith(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          trendCard,
          const SizedBox(height: 16),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
                  child: SectionHeader(
                    title: '学生成绩趋势明细',
                    subtitle: '按进步幅度从高到低排序，点击学生可查看依据',
                    icon: Icons.format_list_numbered_rounded,
                    trailing: Pill(
                      label: '共 ${ranked.length} 人',
                      color: scheme.primary,
                    ),
                  ),
                ),
                LayoutBuilder(
                  builder: (context, constraints) {
                    // 窄屏：固定列宽表格改为卡片列表，避免横向溢出
                    if (constraints.maxWidth < 760) {
                      return Column(
                        children: [
                          for (var i = 0; i < ranked.length; i++)
                            _trendCard(context, ranked[i], i + 1, scheme),
                        ],
                      );
                    }
                    return Column(
                      children: [
                        _trendTableHeader(scheme),
                        for (var i = 0; i < ranked.length; i++) ...[
                          Divider(
                            height: 1,
                            color: scheme.outlineVariant.withValues(alpha: 0.4),
                          ),
                          _trendRow(context, ranked[i], i + 1, scheme),
                        ],
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 顶部结论条里的单个指标：小标签 + 大号结论。
  Widget _summaryBlock(BuildContext context, String label, Widget value) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.2,
            color: scheme.onSurface,
          ),
        ),
        const SizedBox(height: 4),
        value,
      ],
    );
  }

  Widget _trendTableHeader(ColorScheme scheme) {
    final style = TextStyle(
      fontSize: 10.5,
      fontWeight: FontWeight.w700,
      color: scheme.onSurfaceVariant,
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
      color: scheme.surfaceContainerHighest.withValues(alpha: 0.3),
      child: Row(
        children: [
          SizedBox(width: 26, child: Text('#', style: style)),
          SizedBox(width: 150, child: Text('学生', style: style)),
          Expanded(child: Text('历次考试平均分', style: style)),
          SizedBox(
            width: 80,
            child: Text('每次变化', style: style, textAlign: TextAlign.center),
          ),
          SizedBox(
            width: 70,
            child: Text('可信度', style: style, textAlign: TextAlign.center),
          ),
          SizedBox(
            width: 90,
            child: Text('下次预计', style: style, textAlign: TextAlign.center),
          ),
          SizedBox(
            width: 110,
            child: Text('趋势判断', style: style, textAlign: TextAlign.center),
          ),
          SizedBox(
            width: 60,
            child: Text('操作', style: style, textAlign: TextAlign.right),
          ),
        ],
      ),
    );
  }

  Widget _trendRow(
    BuildContext context,
    StudentAnalysis item,
    int index,
    ColorScheme scheme,
  ) {
    final palette = context.palette;
    final confidence = trendConfidenceLabel(item.trend.r2);
    final confidenceColor = item.trend.r2 >= 0.85
        ? palette.success
        : (item.trend.r2 >= 0.6 ? palette.gold : scheme.onSurfaceVariant);
    return InkWell(
      onTap: () => showDialog(
        context: context,
        builder: (_) => ScoreDetailDialog(analysis: item),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        child: Row(
          children: [
            SizedBox(
              width: 26,
              child: Text(
                '$index',
                style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
              ),
            ),
            SizedBox(
              width: 150,
              child: Text(
                item.student.name,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Expanded(
              // 横屏的可用列宽较窄时，历次成绩自动换行而不是溢出遮挡。
              child: Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final entry in item.trend.history)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerHighest.withValues(
                          alpha: 0.55,
                        ),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        entry.toStringAsFixed(1),
                        style: const TextStyle(fontSize: 10.5),
                      ),
                    ),
                ],
              ),
            ),
            SizedBox(
              width: 80,
              child: Text(
                '${item.trend.slope >= 0 ? '+' : ''}${item.trend.slope.toStringAsFixed(1)} 分',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: item.trend.direction >= 0
                      ? palette.success
                      : palette.danger,
                ),
              ),
            ),
            SizedBox(
              width: 70,
              child: Text(
                confidence,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: confidenceColor,
                ),
              ),
            ),
            SizedBox(
              width: 90,
              child: Text(
                '${item.trend.predicted.toStringAsFixed(1)} 分',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            SizedBox(
              width: 110,
              child: Center(
                child: TrendTag(
                  direction: item.trend.direction,
                  label: item.trend.label,
                ),
              ),
            ),
            SizedBox(
              width: 60,
              child: Align(
                alignment: Alignment.centerRight,
                child: Icon(
                  Icons.chevron_right_rounded,
                  size: 17,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 窄屏趋势卡片：姓名 + 每次变化 + 历次成绩 + 可信度 / 预计。
  Widget _trendCard(
    BuildContext context,
    StudentAnalysis item,
    int index,
    ColorScheme scheme,
  ) {
    final palette = context.palette;
    final positive = item.trend.direction >= 0;
    final trendColor = positive ? palette.success : palette.danger;
    final confidence = trendConfidenceLabel(item.trend.r2);
    final confidenceColor = item.trend.r2 >= 0.85
        ? palette.success
        : (item.trend.r2 >= 0.6 ? palette.gold : scheme.onSurfaceVariant);
    return InkWell(
      onTap: () => showDialog(
        context: context,
        builder: (_) => ScoreDetailDialog(analysis: item),
      ),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color: scheme.outlineVariant.withValues(alpha: 0.4),
            ),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                SizedBox(
                  width: 22,
                  child: Text(
                    '$index',
                    style: TextStyle(
                      fontSize: 11,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    item.student.name,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text(
                  '每次${item.trend.slope >= 0 ? '+' : ''}${item.trend.slope.toStringAsFixed(1)} 分',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: trendColor,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 7),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final entry in item.trend.history)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHighest.withValues(
                        alpha: 0.55,
                      ),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      entry.toStringAsFixed(1),
                      style: const TextStyle(fontSize: 10.5),
                    ),
                  ),
                _miniTag(scheme, '可信度 $confidence', color: confidenceColor),
                _miniTag(
                  scheme,
                  '预计 ${item.trend.predicted.toStringAsFixed(1)} 分',
                ),
                TrendTag(
                  direction: item.trend.direction,
                  label: item.trend.label,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _miniTag(ColorScheme scheme, String text, {Color? color}) {
    final tone = color ?? scheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10,
          color: tone,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 学业预警
// ---------------------------------------------------------------------------

class _RiskTab extends StatelessWidget {
  const _RiskTab({required this.provider});

  final StudentProvider provider;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = context.palette;
    final risky = provider.riskyStudents;
    final compact = context.isCompactLayout;

    final summaryCards = <Widget>[
      _summaryCard(
        context,
        label: '高风险',
        count: provider.riskSummary.high,
        desc: '立即介入 · 风险分 ≥ 70',
        color: palette.danger,
        icon: Icons.warning_amber_rounded,
      ),
      _summaryCard(
        context,
        label: '中风险',
        count: provider.riskSummary.middle,
        desc: '持续跟踪 · 风险分 30~69',
        color: palette.warning,
        icon: Icons.error_outline_rounded,
      ),
      _summaryCard(
        context,
        label: '低风险',
        count: provider.riskSummary.low,
        desc: '状态良好 · 风险分 < 30',
        color: palette.success,
        icon: Icons.verified_outlined,
      ),
    ];

    final riskListCard = AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
            child: SectionHeader(
              title: '需要关注的学生',
              subtitle: '按风险分从高到低排序，点击可查看详细依据',
              icon: Icons.notification_important_outlined,
              trailing: Pill(label: '${risky.length} 人', color: palette.danger),
            ),
          ),
          if (risky.isEmpty)
            const EmptyState(
              icon: Icons.emoji_events_outlined,
              title: '当前没有预警学生',
              message: '所有学生成绩状态良好',
              compact: true,
            )
          else
            for (var i = 0; i < risky.length; i++) ...[
              if (i > 0)
                Divider(
                  height: 1,
                  color: scheme.outlineVariant.withValues(alpha: 0.4),
                ),
              _riskStudentTile(context, risky[i], scheme),
            ],
        ],
      ),
    );

    Widget buildInterventionCard({required bool fill}) => AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeader(
            title: '预警处置建议',
            subtitle: '按风险优先级，把预警变成本周可执行的行动',
            icon: Icons.playlist_add_check_circle_outlined,
          ),
          const SizedBox(height: 10),
          if (fill) const Spacer(),
          _riskActionRow(
            context,
            icon: Icons.warning_amber_rounded,
            color: palette.danger,
            title: '高风险 · ${provider.riskSummary.high} 人',
            detail: provider.riskSummary.high > 0
                ? '立即介入，优先安排一对一沟通'
                : '暂无高风险，保持当前节奏',
          ),
          if (fill) const Spacer(),
          _riskActionRow(
            context,
            icon: Icons.error_outline_rounded,
            color: palette.warning,
            title: '中风险 · ${provider.riskSummary.middle} 人',
            detail: provider.riskSummary.middle > 0
                ? '本周优先沟通 ${risky.first.student.name}，持续跟踪变化'
                : '暂无中风险，继续观察',
          ),
          if (fill) const Spacer(),
          _riskActionRow(
            context,
            icon: Icons.verified_outlined,
            color: palette.success,
            title: '低风险 · ${provider.riskSummary.low} 人',
            detail: '保持观察，鼓励优势科目继续提升',
          ),
          // 宽屏与右卡等高时，把占比进度块压到卡片底部，避免底部留白
          if (fill) const Spacer() else const SizedBox(height: 8),
          Row(
            children: [
              Text(
                '需关注占比',
                style: TextStyle(fontSize: 10, color: scheme.onSurfaceVariant),
              ),
              const Spacer(),
              Text(
                '${risky.length} / ${provider.analyses.length} 人',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: provider.analyses.isEmpty
                  ? 0
                  : (risky.length / provider.analyses.length).clamp(0.0, 1.0),
              minHeight: 5,
              backgroundColor: scheme.surfaceContainerHighest.withValues(
                alpha: 0.7,
              ),
              valueColor: AlwaysStoppedAnimation<Color>(palette.warning),
            ),
          ),
        ],
      ),
    );

    final factorNames = const ['平均分水平', '成绩趋势', '不及格占比', '最低单科'];
    final factorAverages = <String, double>{};
    for (final name in factorNames) {
      final values = <double>[];
      for (final student in risky) {
        for (final factor in student.risk.factors) {
          if (factor.name == name) values.add(factor.score.toDouble());
        }
      }
      factorAverages[name] = values.isEmpty
          ? 0
          : values.reduce((a, b) => a + b) / values.length;
    }

    Widget buildFactorCard({required bool fill}) => AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeader(
            title: '风险因子分布',
            subtitle: '预警学生四项因子平均得分',
            icon: Icons.radar_rounded,
          ),
          if (fill) const Spacer() else const SizedBox(height: 10),
          if (risky.isEmpty)
            const EmptyState(
              icon: Icons.verified_outlined,
              title: '当前没有预警学生',
              compact: true,
            )
          else ...[
            if (fill) const Spacer(),
            for (var i = 0; i < factorNames.length; i++) ...[
              _factorRow(context, factorNames[i], factorAverages[factorNames[i]] ?? 0),
              if (fill) const Spacer() else const SizedBox(height: 9),
            ],
            Text(
              '基于 ${risky.length} 名预警学生 · 得分越高越需要关注',
              style: TextStyle(fontSize: 9.5, color: scheme.onSurfaceVariant),
            ),
          ],
        ],
      ),
    );

    Widget buildModelCard({required bool fill}) => AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeader(
            title: '预警判定规则',
            subtitle: '综合四个方面，给出一个关注分',
            icon: Icons.rule_rounded,
          ),
          const SizedBox(height: 10),
          if (fill) const Spacer(),
          _factorWeightRow('平均分水平', '主要', scheme),
          if (fill) const Spacer(),
          _factorWeightRow('成绩趋势', '重要', scheme),
          if (fill) const Spacer(),
          _factorWeightRow('不及格占比', '较重要', scheme),
          if (fill) const Spacer(),
          _factorWeightRow('最低单科', '辅助', scheme),
          if (fill) const Spacer() else const SizedBox(height: 10),
          Text(
            '关注分越高，越需要优先沟通和帮助：70 分以上为高风险，'
            '30～69 分为中风险，30 分以下为低风险。'
            '点击学生可查看具体原因和建议。',
            style: TextStyle(
              fontSize: 10.5,
              height: 1.6,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );

    Widget buildDonutCard({required bool fill}) => AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeader(
            title: '风险等级分布',
            subtitle: '高 / 中 / 低风险人数',
            icon: Icons.donut_small_rounded,
          ),
          if (fill) const Spacer() else const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              final total = provider.analyses.length;
              final segments = <ChartSegment>[
                ChartSegment(
                  label: '高',
                  value: provider.riskSummary.high,
                  color: palette.danger,
                ),
                ChartSegment(
                  label: '中',
                  value: provider.riskSummary.middle,
                  color: palette.warning,
                ),
                ChartSegment(
                  label: '低',
                  value: provider.riskSummary.low,
                  color: palette.success,
                ),
              ];
              final chart = DonutChart(
                segments: segments,
                size: 142,
                strokeWidth: 18,
                centerValue: '$total',
                centerTitle: '学生总数',
                segmentGap: 2.5,
              );
              final legend = Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final segment in segments)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: segment.color,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 7),
                          Text(
                            '${segment.label}风险',
                            style: const TextStyle(fontSize: 11.5),
                          ),
                          const Spacer(),
                          Text(
                            '${segment.value} 人',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(width: 7),
                          SizedBox(
                            width: 32,
                            child: Text(
                              total == 0
                                  ? '0%'
                                  : '${(segment.value / total * 100).round()}%',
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
                ],
              );
              if (constraints.maxWidth < 300) {
                return Column(
                  children: [chart, const SizedBox(height: 10), legend],
                );
              }
              // 圆环 + 定宽图例整体居中：图例不再被拉满整行，
              // 名称与数值之间不会出现大段空白。
              return Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  chart,
                  const SizedBox(width: 26),
                  SizedBox(width: 194, child: legend),
                ],
              );
            },
          ),
          if (fill) const Spacer(),
        ],
      ),
    );

    return SingleChildScrollView(
      padding: context.pagePadding.copyWith(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 窄屏：三张摘要卡改为上下堆叠，避免数值被压扁
          if (compact)
            Column(
              children: [
                for (var i = 0; i < summaryCards.length; i++) ...[
                  if (i > 0) const SizedBox(height: 10),
                  summaryCards[i],
                ],
              ],
            )
          else
            Row(
              children: [
                for (var i = 0; i < summaryCards.length; i++) ...[
                  if (i > 0) const SizedBox(width: 14),
                  Expanded(child: summaryCards[i]),
                ],
              ],
            ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth < 900) {
                return Column(
                  children: [
                    buildInterventionCard(fill: false),
                    const SizedBox(height: 14),
                    riskListCard,
                    const SizedBox(height: 14),
                    buildModelCard(fill: false),
                    const SizedBox(height: 14),
                    buildDonutCard(fill: false),
                    const SizedBox(height: 14),
                    buildFactorCard(fill: false),
                  ],
                );
              }
              // 宽屏统一卡片高度：右列「预警判定规则 / 风险等级分布 / 风险因子分布」
              // 三张卡与左侧「预警处置建议」完全等高，卡片内部用 Spacer 均匀分布内容，
              // 顶边、底边与内容节奏全部对齐。
              const double wideCardHeight = 256;
              Widget fixedHeight(Widget card) => SizedBox(
                height: wideCardHeight,
                width: double.infinity,
                child: card,
              );
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 3,
                    child: Column(
                      children: [
                        fixedHeight(buildInterventionCard(fill: true)),
                        const SizedBox(height: 16),
                        riskListCard,
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    flex: 2,
                    child: Column(
                      children: [
                        fixedHeight(buildModelCard(fill: true)),
                        const SizedBox(height: 16),
                        fixedHeight(buildDonutCard(fill: true)),
                        const SizedBox(height: 16),
                        fixedHeight(buildFactorCard(fill: true)),
                      ],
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

  /// 单行因子：名称 + 进度条 + 分值（不再使用嵌套小卡片，避免"卡中卡"）。
  Widget _factorRow(BuildContext context, String name, double value) {
    final scheme = Theme.of(context).colorScheme;
    final palette = context.palette;
    final color = value >= 60
        ? palette.danger
        : (value >= 30 ? palette.warning : palette.success);
    return Row(
      children: [
        SizedBox(
          width: 70,
          child: Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            // 用主文字色而不是次要灰蓝：与右侧彩色分值形成清晰的主次关系
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: scheme.onSurface,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: ProgressBar(
            value: (value / 100).clamp(0.0, 1.0),
            height: 7,
            color: color,
          ),
        ),
        const SizedBox(width: 12),
        SizedBox(
          width: 28,
          child: Text(
            value.toStringAsFixed(0),
            textAlign: TextAlign.right,
            style: TextStyle(
              fontFamily: 'Manrope',
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ),
      ],
    );
  }

  Widget _factorTile(BuildContext context, String name, double value) {
    final scheme = Theme.of(context).colorScheme;
    final palette = context.palette;
    final color = value >= 60
        ? palette.danger
        : (value >= 30 ? palette.warning : palette.success);
    return Container(
      padding: const EdgeInsets.fromLTRB(9, 8, 9, 9),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.045),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: color.withValues(alpha: 0.12)),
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
                    fontSize: 9.5,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Text(
                value.toStringAsFixed(0),
                style: TextStyle(
                  fontFamily: 'Manrope',
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          ProgressBar(
            value: (value / 100).clamp(0.0, 1.0),
            height: 5,
            color: color,
          ),
        ],
      ),
    );
  }

  Widget _riskActionRow(
    BuildContext context, {
    required IconData icon,
    required Color color,
    required String title,
    required String detail,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, size: 17, color: color),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  detail,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 9.5,
                    height: 1.35,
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

  Widget _riskStudentTile(
    BuildContext context,
    StudentAnalysis item,
    ColorScheme scheme,
  ) {
    final color = context.palette.riskColor(item.risk.level);
    return InkWell(
      onTap: () => showDialog(
        context: context,
        builder: (_) => ScoreDetailDialog(analysis: item),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 38,
              height: 38,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Text(
                item.student.name.isEmpty
                    ? '?'
                    : item.student.name.substring(0, 1),
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 用 Wrap 代替 Row，窄屏下姓名、均分与预警徽标自动换行
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        item.student.name,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '均分 ${item.average.toStringAsFixed(1)} · 预测 ${item.trend.predicted.toStringAsFixed(1)}',
                        style: TextStyle(
                          fontSize: 10.5,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      RiskChip(level: item.risk.level, score: item.risk.score),
                    ],
                  ),
                  const SizedBox(height: 5),
                  for (final reason in item.risk.reasons.take(2))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: Row(
                        children: [
                          Container(
                            width: 4,
                            height: 4,
                            decoration: BoxDecoration(
                              color: color,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              reason,
                              style: TextStyle(
                                fontSize: 10.8,
                                color: scheme.onSurfaceVariant,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      Expanded(
                        child: ProgressBar(
                          value: item.risk.score / 100,
                          height: 6,
                          color: color,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Flexible(
                        child: Text(
                          item.risk.suggestion,
                          style: TextStyle(fontSize: 10, color: color),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _factorWeightRow(String factor, String level, ColorScheme scheme) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              factor,
              style: TextStyle(fontSize: 11.5, color: scheme.onSurface),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              level,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: scheme.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryCard(
    BuildContext context, {
    required String label,
    required int count,
    required String desc,
    required Color color,
    required IconData icon,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return AppCard(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [color.withValues(alpha: 0.08), color.withValues(alpha: 0.012)],
      ),
      borderSide: BorderSide(color: color.withValues(alpha: 0.14)),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: color.withValues(alpha: 0.12)),
            ),
            child: Icon(icon, size: 22, color: color),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: color,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '$count 人',
                      style: const TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  desc,
                  style: TextStyle(
                    fontSize: 9.5,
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
}

// ---------------------------------------------------------------------------
// 短板诊断
// ---------------------------------------------------------------------------

class _WeaknessTab extends StatelessWidget {
  const _WeaknessTab({required this.provider});

  final StudentProvider provider;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = context.palette;
    final courseStats = [...provider.courseStats]
      ..sort((a, b) => a.average.compareTo(b.average));
    final classAverage = provider.stats.average;
    final studentsWithWeakness = provider.analyses
        .where((a) => a.weaknesses.isNotEmpty)
        .toList();
    final weaknessCounts = <int, int>{};
    for (final analysis in provider.analyses) {
      for (final weakness in analysis.weaknesses) {
        final id = weakness.course.id;
        weaknessCounts[id] = (weaknessCounts[id] ?? 0) + 1;
      }
    }
    final weakRanked = [...courseStats]
      ..sort(
        (a, b) => (weaknessCounts[b.course.id] ?? 0).compareTo(
          weaknessCounts[a.course.id] ?? 0,
        ),
      );
    final mostWeakCourse =
        weakRanked.isNotEmpty &&
            (weaknessCounts[weakRanked.first.course.id] ?? 0) > 0
        ? weakRanked.first.course
        : null;

    final courseCard = AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const SectionHeader(
            title: '课程难度分析',
            subtitle: '以班级平均分为基准，识别整体偏难的课程',
            icon: Icons.medical_information_outlined,
          ),
          const SizedBox(height: 14),
          for (final stat in courseStats)
            Padding(
              padding: const EdgeInsets.only(bottom: 13),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      SizedBox(
                        width: 88,
                        child: Text(
                          stat.course.name,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Expanded(
                        child: ProgressBar(
                          value: stat.average / 100,
                          height: 8,
                          color: stat.average >= classAverage
                              ? palette.success
                              : palette.warning,
                        ),
                      ),
                      const SizedBox(width: 9),
                      SizedBox(
                        width: 42,
                        child: Text(
                          stat.average.toStringAsFixed(1),
                          textAlign: TextAlign.right,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      SizedBox(
                        width: 52,
                        child: Text(
                          stat.average >= classAverage
                              ? '高于班均'
                              : '低 ${(classAverage - stat.average).toStringAsFixed(1)}',
                          style: TextStyle(
                            fontSize: 9.5,
                            color: stat.average >= classAverage
                                ? palette.success
                                : palette.warning,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Padding(
                    padding: const EdgeInsets.only(left: 88),
                    child: Text(
                      '及格率 ${stat.passRate.toStringAsFixed(0)}% · 标准差 ${stat.stdDev.toStringAsFixed(1)}',
                      style: TextStyle(
                        fontSize: 9.5,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );

    final ruleCard = AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeader(
            title: '短板判定规则',
            subtitle: '低于班均越多，越需要优先关注',
            icon: Icons.straighten_rounded,
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.compare_arrows_rounded,
                  size: 16,
                  color: scheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '单科低于班均越多，越可能成为短板',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: scheme.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 9),
          Text(
            '系统先比较单科与班级平均分，再按差距排序；每名学生最多列出 3 门优先课程。',
            style: TextStyle(
              fontSize: 10,
              height: 1.55,
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest.withValues(alpha: 0.24),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: scheme.outlineVariant.withValues(alpha: 0.42),
              ),
            ),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _ruleStep(context, '01', '对比班均', '单科 vs 班均')),
                  VerticalDivider(
                    width: 1,
                    thickness: 1,
                    color: scheme.outlineVariant.withValues(alpha: 0.45),
                  ),
                  Expanded(child: _ruleStep(context, '02', '看差距', '低得越多越优先')),
                  VerticalDivider(
                    width: 1,
                    thickness: 1,
                    color: scheme.outlineVariant.withValues(alpha: 0.45),
                  ),
                  Expanded(
                    child: _ruleStep(context, '03', '最多 3 门', '每生只列前三门'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );

    final distributionCard = AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            title: '本班短板分布',
            subtitle: '按学生命中人数统计',
            icon: Icons.bar_chart_rounded,
            trailing: Pill(
              label:
                  '${studentsWithWeakness.length} / ${provider.analyses.length} 人',
              color: palette.warning,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  children: [
                    for (final stat in courseStats.take(4))
                      _weaknessBar(
                        context,
                        stat,
                        weaknessCounts[stat.course.id] ?? 0,
                        provider.analyses.length,
                        scheme,
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  children: [
                    for (final stat in courseStats.skip(4))
                      _weaknessBar(
                        context,
                        stat,
                        weaknessCounts[stat.course.id] ?? 0,
                        provider.analyses.length,
                        scheme,
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Icon(Icons.insights_rounded, size: 14, color: palette.warning),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    mostWeakCourse == null
                        ? '当前没有明显短板课程'
                        : '最常见短板：${mostWeakCourse.name} · ${weaknessCounts[mostWeakCourse.id] ?? 0} 人命中',
                    style: TextStyle(
                      fontSize: 9.5,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    return SingleChildScrollView(
      padding: context.pagePadding.copyWith(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth < 900) {
                return Column(
                  children: [
                    courseCard,
                    const SizedBox(height: 14),
                    ruleCard,
                    const SizedBox(height: 14),
                    distributionCard,
                  ],
                );
              }
              return IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(flex: 5, child: courseCard),
                    const SizedBox(width: 16),
                    Expanded(
                      flex: 4,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          ruleCard,
                          const SizedBox(height: 16),
                          distributionCard,
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 16),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
                  child: SectionHeader(
                    title: '学生短板与建议',
                    subtitle: '每个学生最多展示 3 门短板课程及对应建议',
                    icon: Icons.tips_and_updates_outlined,
                    trailing: Pill(
                      label: '${studentsWithWeakness.length} 人命中',
                      color: palette.warning,
                    ),
                  ),
                ),
                if (studentsWithWeakness.isEmpty)
                  const EmptyState(title: '暂未发现明显短板', compact: true)
                else
                  for (var i = 0; i < studentsWithWeakness.length; i++) ...[
                    if (i > 0)
                      Divider(
                        height: 1,
                        color: scheme.outlineVariant.withValues(alpha: 0.4),
                      ),
                    _weaknessRow(context, studentsWithWeakness[i], scheme),
                  ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _weaknessBar(
    BuildContext context,
    CourseStat stat,
    int count,
    int total,
    ColorScheme scheme,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  stat.course.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 9.5),
                ),
              ),
              const SizedBox(width: 4),
              Text(
                '$count 人',
                style: TextStyle(fontSize: 8.5, color: scheme.onSurfaceVariant),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ProgressBar(
            value: count / (total == 0 ? 1 : total),
            height: 6,
            color: count > 0
                ? const Color(0xFFE8590C)
                : const Color(0xFF00A98F),
          ),
        ],
      ),
    );
  }

  Widget _ruleStep(
    BuildContext context,
    String number,
    String title,
    String desc,
  ) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.09),
              shape: BoxShape.circle,
            ),
            child: Text(
              number,
              style: TextStyle(
                fontFamily: 'Manrope',
                fontSize: 9.5,
                fontWeight: FontWeight.w800,
                color: scheme.primary,
              ),
            ),
          ),
          const SizedBox(height: 7),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 2),
          Text(
            desc,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 8.5, color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }

  Widget _weaknessRow(
    BuildContext context,
    StudentAnalysis item,
    ColorScheme scheme,
  ) {
    final count = item.weaknesses.length;
    final studentHeader = Row(
      children: [
        Container(
          width: 32,
          height: 32,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: scheme.primary.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(9),
          ),
          child: Text(
            item.student.name.isEmpty ? '?' : item.student.name.substring(0, 1),
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: scheme.primary,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.student.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '均分 ${item.average.toStringAsFixed(1)}',
                style: TextStyle(fontSize: 9.5, color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ],
    );

    Widget weaknessLine(WeaknessInfo weakness) {
      final pill = Pill(
        label:
            '${weakness.course.name}  ${gapToClassAverageText(weakness.delta)}',
        color: weakness.zScore <= -1
            ? context.palette.danger
            : context.palette.warning,
      );
      final suggestion = Text(
        weakness.suggestion,
        style: TextStyle(
          fontSize: 10.8,
          height: 1.55,
          color: scheme.onSurfaceVariant,
        ),
      );
      return LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < 560) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [pill, const SizedBox(height: 5), suggestion],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 208,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: pill,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(child: suggestion),
            ],
          );
        },
      );
    }

    return InkWell(
      onTap: () => showDialog(
        context: context,
        builder: (_) => ScoreDetailDialog(analysis: item),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            studentHeader,
            const SizedBox(height: 11),
            for (var i = 0; i < count; i++) ...[
              if (i > 0) const SizedBox(height: 8),
              weaknessLine(item.weaknesses[i]),
            ],
          ],
        ),
      ),
    );
  }
}
