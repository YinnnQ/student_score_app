import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/app_info.dart';
import '../core/app_theme.dart';
import '../providers/auth_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/student_provider.dart';
import '../services/file_exchange_service.dart';
import '../services/report_export_service.dart';
import 'dialogs/class_picker_sheet.dart';
import 'dialogs/score_grid_dialog.dart';
import 'dialogs/student_form_dialog.dart';
import 'pages/ai_analysis_page.dart';
import 'pages/analysis_page.dart';
import 'pages/dashboard_page.dart';
import 'pages/manage_page.dart';
import 'pages/settings_page.dart';
import 'pages/students_page.dart';
import 'responsive.dart';
import 'widgets/common.dart';
import 'widgets/class_selector.dart';

/// 应用主框架。
///
/// 双端布局：
/// - 宽屏（≥ 900dp，Windows 桌面）：左侧导航 + 顶部工具栏 + 内容区；
/// - 窄屏（< 900dp，Android 手机）：顶部 AppBar + 底部 NavigationBar + 单列内容。
///
/// 两端共用同一个 [IndexedStack]，切换页面不会重建页面 State，
/// 滚动位置、筛选条件、搜索框内容都能保留。
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => AppShellState();
}

class AppShellState extends State<AppShell>
    with SingleTickerProviderStateMixin {
  int _index = 0;

  /// 页面切换过渡：新页面淡入并轻微上移。
  /// 只做透明度与位移变换，不改变布局，IndexedStack 的页面状态仍然保留。
  late final AnimationController _pageTransition;
  late final Animation<double> _pageOpacity;
  late final Animation<Offset> _pageOffset;
  final GlobalKey<AiAnalysisPageState> _aiPageKey =
      GlobalKey<AiAnalysisPageState>();
  final GlobalKey<StudentsPageState> _studentsPageKey =
      GlobalKey<StudentsPageState>();
  final ScrollController _dashboardScroll = ScrollController();
  String? _lastShownError;

  static const List<
    ({IconData icon, IconData selectedIcon, String label, String subtitle})
  >
  _navItems = [
    (
      icon: Icons.dashboard_customize_outlined,
      selectedIcon: Icons.dashboard_customize_rounded,
      label: '数据概览',
      subtitle: '班级整体表现',
    ),
    (
      icon: Icons.groups_2_outlined,
      selectedIcon: Icons.groups_2_rounded,
      label: '学生管理',
      subtitle: '信息与成绩维护',
    ),
    (
      icon: Icons.query_stats_outlined,
      selectedIcon: Icons.query_stats_rounded,
      label: '成绩分析',
      subtitle: '分布与课程对比',
    ),
    (
      icon: Icons.auto_awesome_outlined,
      selectedIcon: Icons.auto_awesome_rounded,
      label: '智能分析',
      subtitle: '预测 · 预警 · 诊断',
    ),
    (
      icon: Icons.school_outlined,
      selectedIcon: Icons.school_rounded,
      label: '课程与考试',
      subtitle: '课程学分与考试场次',
    ),
    (
      icon: Icons.tune_outlined,
      selectedIcon: Icons.tune_rounded,
      label: '系统设置',
      subtitle: '规则与数据管理',
    ),
  ];

  /// 导航项的识别色并不写死：由当前主题的 [AppPalette.navAccents] 提供，
  /// 切换浅蓝 / 浅紫配色时会整体跟随，不会出现“另起一套配色”的割裂感。

  /// 移动端底部导航只放 5 个入口：课程与考试折叠进“系统设置”，
  /// 可在设置页的入口卡片或顶部“更多操作”菜单中进入（索引 4）。
  static const List<int> _mobileNavOrder = <int>[0, 1, 2, 3, 5];

  /// 当前页面在底部导航中的选中位置。
  ///
  /// 课程与考试页（索引 4）折叠在“系统设置”下，因此高亮设置入口。
  /// 首次进入某页时才构建该页，避免启动时同时构建 6 个重页面。
  final Set<int> _loadedPages = <int>{0};

  int get _mobileSelectedIndex {
    final position = _mobileNavOrder.indexOf(_index);
    return position < 0 ? _mobileNavOrder.length - 1 : position;
  }

  @override
  void initState() {
    super.initState();
    _pageTransition = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
      value: 1,
    );
    _pageOpacity = CurvedAnimation(
      parent: _pageTransition,
      curve: Curves.easeOut,
    );
    _pageOffset = Tween<Offset>(begin: const Offset(0, 0.012), end: Offset.zero)
        .animate(
          CurvedAnimation(parent: _pageTransition, curve: Curves.easeOutCubic),
        );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<SettingsProvider>().load();
      final students = context.read<StudentProvider>();
      // 主框架因窗口变化或测试挂载而重建时，不重复初始化已就绪的数据。
      // 首次启动的 Provider 默认处于 loading，仍会正常打开数据库。
      if (students.isLoading) students.initialize();
    });
  }

  @override
  void dispose() {
    _pageTransition.dispose();
    _dashboardScroll.dispose();
    super.dispose();
  }

  /// 概览页滚动到指定位置（截图采集与页面内跳转使用）。
  void scrollDashboard(double offset) {
    if (!_dashboardScroll.hasClients) return;
    _dashboardScroll.jumpTo(
      offset.clamp(0, _dashboardScroll.position.maxScrollExtent),
    );
  }

  /// 页面跳转（供导航栏与页面内快捷入口调用）。
  void goTo(int index) {
    if (index < 0 || index > 5) return;
    _loadedPages.add(index);
    if (_index == index) return;
    setState(() => _index = index);
    _pageTransition.forward(from: 0);
  }

  /// 切换到智能分析的指定标签页（0 趋势预测 / 1 学业预警 / 2 短板诊断）。
  void setAiTab(int tab) {
    goTo(3);
    // IndexedStack 会保留页面状态，直接切换标签即可；
    // 若尚未挂载则延迟到下一帧再尝试一次。
    final state = _aiPageKey.currentState;
    if (state != null) {
      state.selectTab(tab);
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _aiPageKey.currentState?.selectTab(tab);
      });
    }
  }

  /// 跳转到学生管理并设置筛选条件。
  void goToStudents({StudentFilter? filter, String? query}) {
    final provider = context.read<StudentProvider>();
    if (filter != null) provider.setFilter(filter);
    if (query != null) provider.setQuery(query);
    goTo(1);
  }

  /// 打开新增学生表单。
  Future<void> openAddStudent() async {
    await showStudentForm(context);
  }

  /// Ctrl+F：切到学生管理并把焦点放进搜索框。
  void focusStudentSearch() {
    goTo(1);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _studentsPageKey.currentState?.focusSearch();
    });
  }

  /// Android 返回键：非首页时先回到概览页，首页时交给系统退出应用。
  ///
  /// 弹窗是独立路由，返回键会先关闭弹窗（由弹窗自身的 PopScope 处理），
  /// 不会被这里拦截。
  void _handleBack(bool didPop, Object? result) {
    if (didPop) return;
    if (_index != 0) {
      setState(() => _index = 0);
      _pageTransition.forward(from: 0);
    }
  }

  /// 页面副标题（桌面顶栏 / 移动端 AppBar）。
  ///
  /// 移动端 [withClass] = true，在副标题最前面显示当前班级，
  /// 这样 AppBar 只保留一个班级图标按钮，不再放占空间的班级胶囊。
  String _subtitleOf(StudentProvider provider, {bool withClass = false}) {
    final prefix = withClass ? '${provider.selectedClassName} · ' : '';
    switch (_index) {
      case 0:
        return withClass
            ? '${prefix}${provider.stats.total} 人有成绩'
            : '班级整体表现 · 本次考试 ${provider.stats.total} 人有成绩';
      case 1:
        return withClass
            ? '${prefix}${provider.analyses.length} 名学生'
            : '${provider.analyses.length} 名学生 · 当前考试：${provider.currentExam?.name ?? '—'}';
      case 2:
        return withClass ? '${prefix}成绩结构分析' : '按课程与分数段分析班级成绩结构';
      case 3:
        return withClass ? '${prefix}趋势 / 预警 / 短板' : '看趋势、找风险、补短板，全部在本机完成';
      case 4:
        return withClass
            ? '${prefix}${provider.courses.length} 门课程 · ${provider.exams.length} 场考试'
            : '${provider.courses.length} 门课程 · ${provider.exams.length} 场考试';
      default:
        return withClass ? '${prefix}及格线 / 主题 / 数据' : '及格线、主题与数据管理';
    }
  }

  List<Widget> _buildPages() {
    return <Widget>[
      if (_loadedPages.contains(0))
        DashboardPage(
          onNavigate: goTo,
          onOpenStudent: goToStudents,
          onAdd: openAddStudent,
          scrollController: _dashboardScroll,
        )
      else
        const SizedBox.shrink(),
      if (_loadedPages.contains(1))
        StudentsPage(key: _studentsPageKey)
      else
        const SizedBox.shrink(),
      if (_loadedPages.contains(2))
        AnalysisPage(onAdd: openAddStudent)
      else
        const SizedBox.shrink(),
      if (_loadedPages.contains(3))
        AiAnalysisPage(key: _aiPageKey, onAdd: openAddStudent)
      else
        const SizedBox.shrink(),
      if (_loadedPages.contains(4))
        const ManagePage()
      else
        const SizedBox.shrink(),
      if (_loadedPages.contains(5))
        SettingsPage(onOpenManage: () => goTo(4))
      else
        const SizedBox.shrink(),
    ];
  }

  /// 加载 / 刷新失败时除页面错误态外，再给一次全局 SnackBar 反馈。
  void _showErrorIfNeeded(StudentProvider provider) {
    final error = provider.error;
    if (error == null) {
      _lastShownError = null;
      return;
    }
    if (_lastShownError == error) return;
    _lastShownError = error;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error),
          action: SnackBarAction(label: '重试', onPressed: provider.refresh),
        ),
      );
    });
  }

  /// 手动刷新并给出明确反馈，避免 F5 只有静默重绘。
  Future<void> _refresh(StudentProvider provider) async {
    final messenger = ScaffoldMessenger.of(context);
    await provider.refresh();
    if (!mounted) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          provider.error == null ? '数据已刷新' : '刷新失败：${provider.error}',
        ),
      ),
    );
  }

  /// Ctrl+E：导出当前考试 CSV，并在移动端提供分享入口。
  Future<void> _exportCsv(StudentProvider provider) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final path = await provider.exportCsv();
      if (!mounted) return;
      final canShare = FileExchangeService.canShare;
      messenger.showSnackBar(
        SnackBar(
          content: Text(canShare ? '成绩单已导出，可分享到其他应用' : '成绩单已导出：$path'),
          duration: const Duration(seconds: 6),
          action: canShare
              ? SnackBarAction(
                  label: '分享',
                  onPressed: () async {
                    try {
                      await FileExchangeService.shareFile(
                        path,
                        text: '学生成绩单 CSV',
                      );
                    } catch (e) {
                      messenger.showSnackBar(
                        SnackBar(content: Text('分享失败：$e')),
                      );
                    }
                  },
                )
              : SnackBarAction(
                  label: '打开文件夹',
                  onPressed: () => ReportExportService.openInExplorer(path),
                ),
        ),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('导出失败：$e')));
    }
  }

  /// 状态栏 / 系统导航栏样式。
  ///
  /// 顶部品牌栏在浅色主题下为浅色玻璃质感，因此状态栏图标取深色；
  /// 深色主题下反转为浅色，保证两端都有足够对比度。
  SystemUiOverlayStyle _overlayStyle(BuildContext context) {
    final palette = context.palette;
    final isDark = palette.isDark;
    return SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
      statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
      // Android 系统手势区保持和页面一致的浅色，避免图表穿透到系统栏。
      systemNavigationBarColor: palette.mobileNavBackground,
      systemNavigationBarIconBrightness: isDark
          ? Brightness.light
          : Brightness.dark,
      systemNavigationBarDividerColor: Colors.transparent,
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<StudentProvider>();
    final pages = _buildPages();
    _showErrorIfNeeded(provider);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: _overlayStyle(context),
      child: PopScope(
        canPop: _index == 0,
        onPopInvokedWithResult: _handleBack,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact = isCompactWidth(constraints.maxWidth);
            return compact
                ? _buildMobileShell(context, provider, pages)
                : _buildDesktopShell(
                    context,
                    provider,
                    pages,
                    constraints.maxWidth,
                  );
          },
        ),
      ),
    );
  }

  /// 窄屏下的考试场次选择：用底部弹窗代替占用 AppBar 宽度的胶囊。
  void _showMobileExamPicker(BuildContext context, StudentProvider provider) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: ConstrainedBox(
          // 考试场次可能较多：限制最大高度并让列表滚动，避免 Column 溢出。
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.7,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const ListTile(
                title: Text(
                  '选择考试场次',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                subtitle: Text('切换后统计、排名与智能分析同步重算'),
              ),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final exam in provider.sortedExams)
                      ListTile(
                        leading: Icon(
                          exam.id == provider.currentExam?.id
                              ? Icons.radio_button_checked_rounded
                              : Icons.radio_button_off_rounded,
                        ),
                        title: Text(exam.name),
                        subtitle: Text(exam.date),
                        onTap: () {
                          provider.selectExam(exam.id);
                          Navigator.of(sheetContext).pop();
                        },
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 桌面端：左侧导航 + 顶部工具栏
  // ---------------------------------------------------------------------------

  Widget _buildDesktopShell(
    BuildContext context,
    StudentProvider provider,
    List<Widget> pages,
    double width,
  ) {
    return Scaffold(
      body: CallbackShortcuts(
        bindings: <ShortcutActivator, VoidCallback>{
          const SingleActivator(LogicalKeyboardKey.keyN, control: true): () =>
              openAddStudent(),
          const SingleActivator(LogicalKeyboardKey.keyB, control: true): () =>
              showScoreGridDialog(context),
          const SingleActivator(LogicalKeyboardKey.keyF, control: true):
              focusStudentSearch,
          const SingleActivator(LogicalKeyboardKey.keyE, control: true): () =>
              _exportCsv(provider),
          const SingleActivator(LogicalKeyboardKey.f5): () =>
              _refresh(provider),
        },
        child: Focus(
          autofocus: true,
          child: Row(
            children: [
              _buildSidebar(context, provider, width >= 1120),
              Expanded(
                child: _pageSurface(
                  context,
                  Column(
                    children: [
                      _buildTopBar(context, provider, width),
                      Expanded(child: _buildContent(context, provider, pages)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 内容区背景：极淡的品牌色环境光，让大面积浅色界面不显单调。
  Widget _pageSurface(BuildContext context, Widget child) {
    final palette = context.palette;
    final isDark = palette.isDark;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: palette.shellGradient,
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            top: -210,
            right: -150,
            child: Container(
              width: 560,
              height: 560,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    palette.shellGlowPrimary.withValues(
                      alpha: isDark ? 0.16 : 0.13,
                    ),
                    palette.shellGlowSecondary.withValues(
                      alpha: isDark ? 0.05 : 0.06,
                    ),
                    palette.shellGlowPrimary.withValues(alpha: 0),
                  ],
                  stops: const [0, 0.58, 1],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -260,
            left: -120,
            child: Container(
              width: 540,
              height: 540,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    palette.shellGlowSecondary.withValues(
                      alpha: isDark ? 0.10 : 0.11,
                    ),
                    palette.shellGlowPrimary.withValues(
                      alpha: isDark ? 0.04 : 0.045,
                    ),
                    palette.shellGlowSecondary.withValues(alpha: 0),
                  ],
                  stops: const [0, 0.58, 1],
                ),
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }

  Widget _buildSidebar(
    BuildContext context,
    StudentProvider provider,
    bool wide,
  ) {
    final width = wide ? 254.0 : 236.0;
    final scheme = Theme.of(context).colorScheme;
    final palette = context.palette;
    final isDark = palette.isDark;
    final titleColor = palette.sidebarTitle;
    final mutedColor = palette.sidebarMuted;
    return LayoutBuilder(
      builder: (context, constraints) {
        final showFooter = constraints.maxHeight >= 560;
        return Container(
          width: width,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: palette.sidebarGradient,
              stops: const [0.0, 0.55, 1.0],
            ),
            border: Border(
              right: BorderSide(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.06)
                    : palette.sidebarBorder,
              ),
            ),
            boxShadow: isDark
                ? null
                : [
                    BoxShadow(
                      color: palette.sidebarShadow.withValues(alpha: 0.07),
                      blurRadius: 30,
                      offset: const Offset(8, 0),
                    ),
                  ],
          ),
          child: Stack(
            children: [
              Positioned(
                top: -130,
                right: -130,
                child: Container(
                  width: 330,
                  height: 330,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        palette.sidebarGlowPrimary.withValues(
                          alpha: isDark ? 0.30 : 0.16,
                        ),
                        palette.sidebarGlowPrimary.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                bottom: -160,
                left: -120,
                child: Container(
                  width: 330,
                  height: 330,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        palette.sidebarGlowSecondary.withValues(
                          alpha: isDark ? 0.22 : 0.12,
                        ),
                        palette.sidebarGlowSecondary.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
              ),
              SafeArea(
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 14, 12, 10),
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(10, 10, 9, 10),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: isDark
                                ? [
                                    Colors.white.withValues(alpha: 0.07),
                                    scheme.secondary.withValues(alpha: 0.05),
                                  ]
                                : [
                                    scheme.primary.withValues(alpha: 0.10),
                                    scheme.secondary.withValues(alpha: 0.05),
                                  ],
                          ),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.10)
                                : scheme.primary.withValues(alpha: 0.14),
                          ),
                          boxShadow: isDark
                              ? null
                              : [
                                  BoxShadow(
                                    color: scheme.primary.withValues(
                                      alpha: 0.08,
                                    ),
                                    blurRadius: 18,
                                    offset: const Offset(0, 6),
                                  ),
                                ],
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              children: [
                                const AppBrandMark(size: 40),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        AppInfo.appName,
                                        style: TextStyle(
                                          color: titleColor,
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 0.1,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        'ACADEMIC INSIGHT',
                                        style: TextStyle(
                                          color: mutedColor.withValues(
                                            alpha: 0.82,
                                          ),
                                          fontSize: 7.6,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 1.5,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isDark
                                        ? Colors.white.withValues(alpha: 0.08)
                                        : Colors.white.withValues(alpha: 0.55),
                                    borderRadius: BorderRadius.circular(7),
                                    border: Border.all(
                                      color: isDark
                                          ? Colors.white.withValues(alpha: 0.10)
                                          : scheme.primary.withValues(
                                              alpha: 0.14,
                                            ),
                                    ),
                                  ),
                                  child: Text(
                                    'v${AppInfo.versionShort}',
                                    style: TextStyle(
                                      fontFamily: 'Manrope',
                                      color: isDark
                                          ? Colors.white.withValues(alpha: 0.62)
                                          : scheme.primary.withValues(
                                              alpha: 0.82,
                                            ),
                                      fontSize: 8,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Container(
                                height: 1,
                                color: isDark
                                    ? Colors.white.withValues(alpha: 0.10)
                                    : scheme.primary.withValues(alpha: 0.12),
                              ),
                            ),
                            ClassSelector(inline: true),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(22, 4, 22, 8),
                      child: Row(
                        children: [
                          Text(
                            '工作台',
                            style: TextStyle(
                              color: isDark
                                  ? Colors.white.withValues(alpha: 0.40)
                                  : scheme.primary.withValues(alpha: 0.55),
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.8,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Container(
                              height: 1,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: isDark
                                      ? [
                                          Colors.white.withValues(alpha: 0.10),
                                          Colors.white.withValues(alpha: 0),
                                        ]
                                      : [
                                          scheme.primary.withValues(
                                            alpha: 0.30,
                                          ),
                                          scheme.secondary.withValues(
                                            alpha: 0.04,
                                          ),
                                        ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                        children: [
                          for (var i = 0; i < _navItems.length; i++)
                            _buildNavItem(context, i, provider),
                        ],
                      ),
                    ),
                    if (showFooter)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 4, 14, 16),
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(14, 13, 14, 12),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: isDark
                                  ? [
                                      Colors.white.withValues(alpha: 0.09),
                                      Colors.white.withValues(alpha: 0.03),
                                    ]
                                  : [
                                      scheme.secondary.withValues(alpha: 0.16),
                                      scheme.primary.withValues(alpha: 0.09),
                                    ],
                            ),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: isDark
                                  ? Colors.white.withValues(alpha: 0.10)
                                  : scheme.secondary.withValues(alpha: 0.26),
                            ),
                            boxShadow: isDark
                                ? null
                                : [
                                    BoxShadow(
                                      color: scheme.secondary.withValues(
                                        alpha: 0.10,
                                      ),
                                      blurRadius: 20,
                                      offset: const Offset(0, 8),
                                    ),
                                  ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 26,
                                    height: 26,
                                    decoration: BoxDecoration(
                                      color: scheme.secondary.withValues(
                                        alpha: isDark ? 0.18 : 0.16,
                                      ),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: scheme.secondary.withValues(
                                          alpha: isDark ? 0.26 : 0.20,
                                        ),
                                      ),
                                    ),
                                    child: Icon(
                                      Icons.shield_outlined,
                                      size: 14,
                                      color: isDark
                                          ? scheme.secondary
                                          : const Color(0xFF0B8FA6),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      '本地优先 · 隐私安全',
                                      style: TextStyle(
                                        color: titleColor,
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  Container(
                                    width: 6,
                                    height: 6,
                                    decoration: BoxDecoration(
                                      color: scheme.secondary,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 9),
                              Text(
                                '数据只保存在这台设备，离线也能完整使用',
                                style: TextStyle(
                                  color: mutedColor.withValues(alpha: 0.84),
                                  fontSize: 9,
                                  height: 1.6,
                                ),
                              ),
                              const SizedBox(height: 9),
                              Row(
                                children: [
                                  _sidebarMetric(
                                    '${provider.analyses.length}',
                                    '学生',
                                    isDark: isDark,
                                  ),
                                  const SizedBox(width: 16),
                                  _sidebarMetric(
                                    '${provider.courses.length}',
                                    '课程',
                                    isDark: isDark,
                                  ),
                                  const Spacer(),
                                  Text(
                                    'SQLite',
                                    style: TextStyle(
                                      fontFamily: 'Manrope',
                                      color: mutedColor.withValues(alpha: 0.72),
                                      fontSize: 8,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.4,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _sidebarMetric(String value, String label, {required bool isDark}) {
    final palette = context.palette;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(
          value,
          style: TextStyle(
            fontFamily: 'Manrope',
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: palette.sidebarTitle,
          ),
        ),
        const SizedBox(width: 3),
        Text(
          label,
          style: TextStyle(
            color: palette.sidebarMuted.withValues(alpha: 0.80),
            fontSize: 8.5,
          ),
        ),
      ],
    );
  }

  Widget _buildNavItem(
    BuildContext context,
    int index,
    StudentProvider provider,
  ) {
    final selected = _index == index;
    final item = _navItems[index];
    final scheme = Theme.of(context).colorScheme;
    final palette = context.palette;
    final isDark = palette.isDark;
    final badge = switch (index) {
      1 => '${provider.analyses.length}',
      3 =>
        provider.riskSummary.high > 0 ? '${provider.riskSummary.high}' : null,
      _ => null,
    };
    final accent = palette.navAccents[index];
    final labelColor = selected
        ? (isDark ? Colors.white : scheme.primary)
        : palette.navInactiveLabel;
    final subtitleColor = selected
        ? (isDark
              ? Colors.white.withValues(alpha: 0.54)
              : scheme.primary.withValues(alpha: 0.60))
        : palette.navInactiveSubtitle;
    // 选中卡恢复上一版：浅色品牌底 + 1px 渐变描边，不再用深色渐变块。
    // 未选中的分色图标块、头卡、页脚和图表保持当前版本不变。
    final borderColors = isDark
        ? [
            scheme.primary.withValues(alpha: 0.40),
            scheme.secondary.withValues(alpha: 0.26),
          ]
        : [
            scheme.primary.withValues(alpha: 0.38),
            scheme.secondary.withValues(alpha: 0.22),
          ];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: CustomPaint(
          foregroundPainter: selected
              ? _NavSelectionBorder(radius: 14, colors: borderColors)
              : null,
          child: Ink(
            decoration: BoxDecoration(
              gradient: selected
                  ? LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: isDark
                          ? [
                              Colors.white.withValues(alpha: 0.085),
                              Colors.white.withValues(alpha: 0.025),
                            ]
                          : [
                              scheme.primary.withValues(alpha: 0.13),
                              scheme.secondary.withValues(alpha: 0.035),
                            ],
                    )
                  : null,
              borderRadius: BorderRadius.circular(14),
              boxShadow: selected && !isDark
                  ? [
                      BoxShadow(
                        color: scheme.primary.withValues(alpha: 0.10),
                        blurRadius: 18,
                        offset: const Offset(0, 6),
                      ),
                    ]
                  : null,
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => goTo(index),
              hoverColor: selected
                  ? null
                  : (isDark
                        ? Colors.white.withValues(alpha: 0.04)
                        : Colors.white.withValues(alpha: 0.62)),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 10, 8),
                child: Row(
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        gradient: selected
                            ? LinearGradient(
                                colors: palette.brandGradient,
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              )
                            : null,
                        color: selected
                            ? null
                            : accent.withValues(alpha: isDark ? 0.18 : 0.10),
                        borderRadius: BorderRadius.circular(9),
                        border: selected
                            ? null
                            : Border.all(
                                color: accent.withValues(
                                  alpha: isDark ? 0.28 : 0.20,
                                ),
                              ),
                        boxShadow: selected
                            ? [
                                BoxShadow(
                                  color: scheme.primary.withValues(alpha: 0.24),
                                  blurRadius: 10,
                                  offset: const Offset(0, 3),
                                ),
                              ]
                            : null,
                      ),
                      child: Icon(
                        selected ? item.selectedIcon : item.icon,
                        size: 18,
                        color: selected
                            ? Colors.white
                            : (isDark
                                  ? accent
                                  : accent.withValues(alpha: 0.92)),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.label,
                            style: TextStyle(
                              fontSize: 12.3,
                              fontWeight: selected
                                  ? FontWeight.w700
                                  : FontWeight.w600,
                              color: labelColor,
                              letterSpacing: 0.1,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 1.5),
                          Text(
                            item.subtitle,
                            style: TextStyle(
                              fontSize: 8.8,
                              height: 1.2,
                              color: subtitleColor,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    if (badge != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: index == 3
                              ? palette.danger
                              : (selected
                                    ? scheme.primary.withValues(alpha: 0.10)
                                    : accent.withValues(
                                        alpha: isDark ? 0.22 : 0.10,
                                      )),
                          borderRadius: BorderRadius.circular(6),
                          border: index == 3
                              ? null
                              : Border.all(
                                  color: selected
                                      ? scheme.primary.withValues(alpha: 0.14)
                                      : accent.withValues(
                                          alpha: isDark ? 0.32 : 0.22,
                                        ),
                                ),
                        ),
                        child: Text(
                          badge,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'Manrope',
                            fontSize: 8.5,
                            fontWeight: FontWeight.w800,
                            // 行高收紧，让数字在胶囊里垂直居中。
                            height: 1.0,
                            color: index == 3
                                ? Colors.white
                                : (selected
                                      ? scheme.primary
                                      : palette.navInactiveLabel),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar(
    BuildContext context,
    StudentProvider provider,
    double width,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final palette = context.palette;
    final isDark = palette.isDark;
    final item = _navItems[_index];
    final showSubtitle = width >= 1120;
    final showUser = width >= 1260;
    return Container(
      height: 90,
      padding: const EdgeInsets.symmetric(horizontal: 26),
      decoration: BoxDecoration(
        color: palette.topBarColor.withValues(alpha: isDark ? 0.94 : 0.84),
        border: Border(
          bottom: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: 0.85),
          ),
        ),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: palette.topBarShadow.withValues(alpha: 0.055),
                  blurRadius: 20,
                  offset: const Offset(0, 7),
                ),
              ],
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  scheme.primary.withValues(alpha: 0.15),
                  scheme.secondary.withValues(alpha: 0.06),
                ],
              ),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: scheme.primary.withValues(alpha: 0.12)),
            ),
            child: Icon(item.selectedIcon, size: 21, color: scheme.primary),
          ),
          const SizedBox(width: 14),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppInfo.semester,
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.25,
                  color: scheme.onSurfaceVariant.withValues(alpha: 0.78),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                item.label,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.7,
                  height: 1.1,
                ),
              ),
              if (showSubtitle) ...[
                const SizedBox(height: 3),
                SizedBox(
                  width: 360,
                  child: Text(
                    _subtitleOf(provider),
                    style: TextStyle(
                      fontSize: 10.5,
                      height: 1.3,
                      color: scheme.onSurfaceVariant,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ],
          ),
          const Spacer(),
          if (provider.exams.isNotEmpty && _index < 4) ...[
            _ExamSelector(provider: provider),
            const SizedBox(width: 9),
          ],
          _topBarIcon(
            context,
            icon: Icons.refresh_rounded,
            tooltip: '刷新数据（F5）',
            onTap: () => _refresh(provider),
          ),
          const SizedBox(width: 7),
          _topBarIcon(
            context,
            icon: Icons.palette_outlined,
            tooltip: '切换配色（4 套循环）',
            onTap: () => _togglePalette(context),
          ),
          const SizedBox(width: 7),
          _topBarIcon(
            context,
            icon: isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
            tooltip: '切换明暗模式',
            onTap: () => _toggleTheme(context),
          ),
          if (showUser) ...[
            const SizedBox(width: 13),
            PopupMenuButton<String>(
              tooltip: '账号',
              position: PopupMenuPosition.under,
              onSelected: (value) async {
                if (value == 'logout') {
                  await context.read<AuthProvider>().signOut();
                }
              },
              itemBuilder: (context) => const [
                PopupMenuItem<String>(
                  value: 'logout',
                  child: Row(
                    children: [
                      Icon(Icons.logout_rounded, size: 17),
                      SizedBox(width: 8),
                      Text('退出登录', style: TextStyle(fontSize: 12.5)),
                    ],
                  ),
                ),
              ],
              child: Container(
              padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
              decoration: BoxDecoration(
                color: Theme.of(context).cardTheme.color,
                borderRadius: BorderRadius.circular(13),
                border: Border.all(
                  color: scheme.outlineVariant.withValues(alpha: 0.78),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: palette.brandGradient,
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      AppInfo.developer.substring(0, 1),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppInfo.developer,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          height: 1.15,
                        ),
                      ),
                      Text(
                        '成绩维护员',
                        style: TextStyle(
                          fontSize: 8.5,
                          height: 1.3,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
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

  Widget _topBarIcon(
    BuildContext context, {
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Theme.of(context).cardTheme.color,
        borderRadius: BorderRadius.circular(11),
        child: InkWell(
          borderRadius: BorderRadius.circular(11),
          onTap: onTap,
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(11),
              border: Border.all(
                color: scheme.outlineVariant.withValues(alpha: 0.78),
              ),
            ),
            child: Icon(icon, size: 18, color: scheme.onSurfaceVariant),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 移动端：AppBar + 底部导航
  // ---------------------------------------------------------------------------

  /// 移动端底部导航图标：未选中用各项识别色的淡色图标砖，选中用品牌渐变砖。
  ///
  /// 这样 Android 底部导航与 Windows 侧边栏的「彩色图标砖 + 渐变选中砖」保持同一套语言。
  Widget _mobileNavIcon(
    int index,
    StudentProvider provider, {
    required bool selected,
  }) {
    final palette = context.palette;
    final accent = palette.navAccents[index];
    Widget tile = AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      width: selected ? 30 : 28,
      height: selected ? 30 : 28,
      decoration: BoxDecoration(
        gradient: selected
            ? LinearGradient(
                colors: palette.brandGradient,
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              )
            : null,
        color: selected ? null : accent.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(selected ? 10 : 9),
        border: selected
            ? Border.all(color: Colors.white.withValues(alpha: 0.35))
            : null,
        boxShadow: selected
            ? [
                BoxShadow(
                  color: accent.withValues(alpha: 0.30),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ]
            : null,
      ),
      child: Icon(
        selected ? _navItems[index].selectedIcon : _navItems[index].icon,
        size: selected ? 17 : 16,
        color: selected ? Colors.white : accent,
      ),
    );
    if (index == 3 && provider.riskSummary.high > 0) {
      tile = Stack(
        clipBehavior: Clip.none,
        children: [
          tile,
          PositionedDirectional(
            top: -4,
            end: -6,
            child: _NavCountBadge(
              count: provider.riskSummary.high,
              color: palette.danger,
            ),
          ),
        ],
      );
    }
    return tile;
  }

  /// iOS 26 风格悬浮玻璃标签栏。
  ///
  /// 与 Material NavigationBar 不同：不用整条底栏，只保留居中的玻璃胶囊；
  /// 选中项展开为图标 + 文字，未选中项只显示图标，切换时宽度平滑过渡。
  Widget _buildIosFloatingTabBar(
    BuildContext context,
    StudentProvider provider,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final palette = context.palette;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final glass = isDark ? const Color(0xFF171A23) : Colors.white;
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(24, 0, 24, 12),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 330),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(30),
              boxShadow: [
                BoxShadow(
                  color: palette.softShadow.withValues(alpha: 0.24),
                  blurRadius: 36,
                  offset: const Offset(0, 16),
                ),
                BoxShadow(
                  color: scheme.primary.withValues(alpha: 0.08),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(30),
              child: BackdropFilter(
                filter: ui.ImageFilter.compose(
                  outer: ui.ImageFilter.matrix(
                    Float64List.fromList([
                      1.035, 0, 0, 0, //
                      0, 1.035, 0, 0, //
                      0, 0, 1, 0, //
                      -5.8, -1.1, 0, 1, //
                    ]),
                  ),
                  inner: ui.ImageFilter.blur(sigmaX: 26, sigmaY: 26),
                ),
                child: Container(
                  height: 60,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        glass.withValues(alpha: isDark ? 0.54 : 0.56),
                        Color.lerp(
                          glass,
                          scheme.primary,
                          isDark ? 0.08 : 0.06,
                        )!.withValues(alpha: isDark ? 0.34 : 0.32),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(
                      color: Colors.white.withValues(
                        alpha: isDark ? 0.12 : 0.26,
                      ),
                      width: 0.8,
                    ),
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Positioned(
                        left: 30,
                        right: 30,
                        top: -12,
                        height: 38,
                        child: IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: RadialGradient(
                                center: Alignment.topCenter,
                                radius: 1.2,
                                colors: [
                                  Colors.white.withValues(
                                    alpha: isDark ? 0.10 : 0.20,
                                  ),
                                  Colors.white.withValues(alpha: 0),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          for (var pos = 0; pos < _mobileNavOrder.length; pos++)
                            _iosFloatingTab(
                              context,
                              provider,
                              pos,
                              selected: pos == _mobileSelectedIndex,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _iosFloatingTab(
    BuildContext context,
    StudentProvider provider,
    int position, {
    required bool selected,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final index = _mobileNavOrder[position];
    final label = _navItems[index].label.replaceAll('数据', '');
    Widget icon = Icon(
      selected ? _navItems[index].selectedIcon : _navItems[index].icon,
      size: selected ? 19 : 22,
      color: selected
          ? scheme.primary
          : scheme.onSurfaceVariant.withValues(alpha: 0.82),
    );
    if (index == 3 && provider.riskSummary.high > 0) {
      icon = Stack(
        clipBehavior: Clip.none,
        children: [
          icon,
          PositionedDirectional(
            top: -4,
            end: -6,
            child: _NavCountBadge(
              count: provider.riskSummary.high,
              color: context.palette.danger,
            ),
          ),
        ],
      );
    }
    return Semantics(
      label: label,
      button: true,
      selected: selected,
      excludeSemantics: true,
      child: Tooltip(
        message: _navItems[index].subtitle,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            HapticFeedback.selectionClick();
            goTo(index);
          },
          child: AnimatedContainer(
            key: ValueKey(
              'mobile-nav-$index-${selected ? 'selected' : 'idle'}',
            ),
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            width: selected ? 90 : 44,
            height: 50,
            padding: EdgeInsets.symmetric(horizontal: selected ? 8 : 0),
            decoration: selected
                ? BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        scheme.primary.withValues(alpha: 0.16),
                        scheme.primary.withValues(alpha: 0.05),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(25),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.34),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: scheme.primary.withValues(alpha: 0.10),
                        blurRadius: 12,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  )
                : null,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                icon,
                if (selected) ...[
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.1,
                        color: scheme.primary,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMobileShell(
    BuildContext context,
    StudentProvider provider,
    List<Widget> pages,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final palette = context.palette;
    final item = _navItems[_index];
    final width = MediaQuery.sizeOf(context).width;
    final narrow = width < 420;
    final showQuickActions = width >= 560;
    final isDark = palette.isDark;
    final foreground = isDark ? Colors.white : palette.sidebarTitle;
    final subtitleColor = isDark
        ? Colors.white.withValues(alpha: 0.62)
        : palette.sidebarMuted;

    return Scaffold(
      // 让页面内容真正延伸到悬浮导航下方，导航不再占据独立底栏。
      extendBody: true,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: Colors.transparent,
        foregroundColor: foreground,
        systemOverlayStyle: _overlayStyle(context),
        elevation: 0,
        scrolledUnderElevation: 0,
        toolbarHeight: 72,
        clipBehavior: Clip.antiAlias,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(26)),
        ),
        leadingWidth: narrow ? 50 : 58,
        leading: Padding(
          padding: EdgeInsets.only(left: narrow ? 12 : 15, top: 16, bottom: 16),
          child: AppBrandMark(size: narrow ? 28 : 34),
        ),
        titleSpacing: 8,
        title: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              item.label,
              style: TextStyle(
                color: foreground,
                fontSize: 17.5,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.2,
                height: 1.2,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            if (!narrow) ...[
              const SizedBox(height: 2),
              Text(
                _subtitleOf(provider, withClass: true),
                style: TextStyle(fontSize: 11, color: subtitleColor),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ] else
              Text(
                _subtitleOf(provider, withClass: true),
                style: TextStyle(
                  fontSize: 8.5,
                  height: 1.3,
                  color: subtitleColor.withValues(alpha: 0.84),
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
          ],
        ),
        actions: [
          IconButton(
            key: const ValueKey('mobile-class-switcher'),
            tooltip: '切换班级（当前 ${provider.selectedClassName}）',
            onPressed: () => showClassPickerSheet(context),
            icon: SizedBox(
              width: 24,
              height: 24,
              child: Stack(
                children: [
                  Positioned(
                    left: 0,
                    top: 1,
                    child: Icon(
                      Icons.groups_2_outlined,
                      size: 20,
                      color: foreground.withValues(alpha: 0.90),
                    ),
                  ),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Icon(
                      Icons.expand_more_rounded,
                      size: 11,
                      color: foreground.withValues(alpha: 0.75),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 2),
          if (provider.exams.isNotEmpty && _index < 4 && width >= 560) ...[
            _ExamSelector(provider: provider, compact: true, onDark: isDark),
            const SizedBox(width: 2),
          ],
          if (showQuickActions)
            IconButton(
              tooltip: '刷新数据',
              onPressed: () => _refresh(provider),
              icon: Icon(
                Icons.refresh_rounded,
                size: 20,
                color: foreground.withValues(alpha: 0.82),
              ),
            ),
          PopupMenuButton<String>(
            tooltip: '更多操作',
            iconColor: foreground,
            icon: Icon(
              Icons.more_horiz_rounded,
              size: 23,
              color: foreground.withValues(alpha: 0.90),
            ),
            onSelected: (value) {
              if (value == 'exam') _showMobileExamPicker(context, provider);
              if (value == 'theme') _toggleTheme(context);
              if (value == 'palette') _togglePalette(context);
              if (value == 'refresh') _refresh(provider);
              if (value == 'manage') goTo(4);
            },
            itemBuilder: (context) => <PopupMenuEntry<String>>[
              if (provider.exams.isNotEmpty)
                const PopupMenuItem(
                  value: 'exam',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.event_note_rounded, size: 19),
                    title: Text('切换考试场次', style: TextStyle(fontSize: 12.5)),
                  ),
                ),
              const PopupMenuItem(
                value: 'manage',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.school_outlined, size: 19),
                  title: Text('课程与考试', style: TextStyle(fontSize: 12.5)),
                ),
              ),
              const PopupMenuItem(
                value: 'palette',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.palette_outlined, size: 19),
                  title: Text('切换配色', style: TextStyle(fontSize: 12.5)),
                ),
              ),
              const PopupMenuItem(
                value: 'theme',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.brightness_6_outlined, size: 19),
                  title: Text('切换明暗模式', style: TextStyle(fontSize: 12.5)),
                ),
              ),
              const PopupMenuItem(
                value: 'refresh',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.refresh_rounded, size: 19),
                  title: Text('刷新数据', style: TextStyle(fontSize: 12.5)),
                ),
              ),
            ],
          ),
          const SizedBox(width: 6),
        ],
        flexibleSpace: Stack(
          children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: palette.mobileHeaderGradient,
                  ),
                ),
              ),
            ),
            Positioned(
              right: -36,
              top: -58,
              child: Container(
                width: 170,
                height: 170,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: palette.mobileHeaderGlowPrimary.withValues(
                    alpha: isDark ? 0.16 : 0.13,
                  ),
                ),
              ),
            ),
            Positioned(
              left: 120,
              bottom: -90,
              child: Container(
                width: 150,
                height: 150,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: palette.mobileHeaderGlowSecondary.withValues(
                    alpha: isDark ? 0.10 : 0.11,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      body: _pageSurface(context, _buildContent(context, provider, pages)),
      floatingActionButton: _index == 1
          ? FloatingActionButton(
              onPressed: openAddStudent,
              tooltip: '新增学生',
              elevation: 6,
              highlightElevation: 8,
              backgroundColor: scheme.primary,
              foregroundColor: scheme.onPrimary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              child: const Icon(Icons.person_add_alt_1_rounded, size: 24),
            )
          : null,
      bottomNavigationBar: _buildIosFloatingTabBar(context, provider),
    );
  }

  /// 页面内容区：加载中 / 加载失败 / 正常内容。
  Widget _buildContent(
    BuildContext context,
    StudentProvider provider,
    List<Widget> pages,
  ) {
    if (provider.isLoading) return const LoadingView();
    if (provider.error != null && provider.analyses.isEmpty) {
      return ErrorView(message: provider.error!, onRetry: provider.initialize);
    }
    return FadeTransition(
      opacity: _pageOpacity,
      child: SlideTransition(
        position: _pageOffset,
        child: IndexedStack(index: _index, children: pages),
      ),
    );
  }

  void _toggleTheme(BuildContext context) {
    final settings = context.read<SettingsProvider>();
    settings.setThemeMode(
      settings.themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark,
    );
  }

  /// 顶部 / 移动端快捷入口：在两套浅色系配色之间循环切换。
  ///
  /// 与设置页的配色卡片共用 [SettingsProvider]，切换结果会写入本地配置，
  /// 因此 Windows 与 Android 重启后都能保持上次选择。
  void _togglePalette(BuildContext context) {
    final settings = context.read<SettingsProvider>();
    final next = settings.themeStyle.next;
    settings.setThemeStyle(next);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('已切换为${next.label} · ${next.colorName}'),
          duration: const Duration(seconds: 2),
        ),
      );
  }
}

/// 考试场次选择器（桌面顶部工具栏与移动端 AppBar 共用）。
class _ExamSelector extends StatelessWidget {
  const _ExamSelector({
    required this.provider,
    this.compact = false,
    this.onDark = false,
  });

  final StudentProvider provider;

  /// 移动端只显示考试名称，隐藏图标，避免 AppBar 拥挤。
  final bool compact;

  /// 位于深色品牌栏上时使用半透明白色样式。
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final current = provider.currentExam;
    final foreground = onDark ? Colors.white : scheme.primary;
    return PopupMenuButton<int>(
      tooltip: '切换考试场次',
      onSelected: provider.selectExam,
      position: PopupMenuPosition.under,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      itemBuilder: (context) => [
        for (final exam in provider.sortedExams)
          PopupMenuItem(
            value: exam.id,
            child: Row(
              children: [
                Icon(
                  exam.id == current?.id
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_off_rounded,
                  size: 16,
                  color: exam.id == current?.id
                      ? scheme.primary
                      : scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 9),
                Text(exam.name, style: const TextStyle(fontSize: 12)),
                const Spacer(),
                Text(
                  exam.date,
                  style: TextStyle(
                    fontSize: 10,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
      ],
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 10 : 12,
          vertical: 8,
        ),
        constraints: const BoxConstraints(
          minHeight: AppBreakpoints.minTapTarget,
        ),
        decoration: BoxDecoration(
          color: onDark
              ? Colors.white.withValues(alpha: 0.10)
              : scheme.primary.withValues(alpha: 0.065),
          borderRadius: BorderRadius.circular(11),
          border: Border.all(
            color: onDark
                ? Colors.white.withValues(alpha: 0.15)
                : scheme.primary.withValues(alpha: 0.16),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!compact) ...[
              Icon(
                Icons.event_note_rounded,
                size: 15,
                color: foreground.withValues(alpha: 0.9),
              ),
              const SizedBox(width: 7),
            ],
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: compact ? 74 : 160),
              child: Text(
                current?.name ?? '选择考试',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: foreground,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 2),
            Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 16,
              color: foreground.withValues(alpha: 0.9),
            ),
          ],
        ),
      ),
    );
  }
}

/// 侧边栏选中项的品牌描边：1px 靛蓝→青绿的渐变，贴合 14dp 圆角。
///
/// 选中卡恢复上一版的浅色品牌底后，用这层描边承担“当前页”的识别；
/// 未选中的分色图标、头卡、页脚和图表不受影响。
class _NavSelectionBorder extends CustomPainter {
  const _NavSelectionBorder({required this.radius, required this.colors});

  final double radius;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 1.1;
    final rect = Offset.zero & size;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: colors,
      ).createShader(rect);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        rect.deflate(strokeWidth / 2),
        Radius.circular(radius - strokeWidth / 2),
      ),
      paint,
    );
  }

  @override
  bool shouldRepaint(_NavSelectionBorder old) {
    if (old.radius != radius || old.colors.length != colors.length) return true;
    for (var i = 0; i < colors.length; i++) {
      if (old.colors[i] != colors[i]) return true;
    }
    return false;
  }
}


/// 导航角标：自绘圆角胶囊 + 容器内居中，
/// 避免 Material Badge 因固定圆形尺寸导致的数字偏下与裁切问题。
class _NavCountBadge extends StatelessWidget {
  const _NavCountBadge({required this.count, required this.color});

  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        '$count',
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.w700,
          height: 1.0,
        ),
      ),
    );
  }
}
