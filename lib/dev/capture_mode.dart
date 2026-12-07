import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';

import '../core/app_info.dart';
import '../core/app_theme.dart';
import '../models/entities.dart';
import '../providers/auth_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/student_provider.dart';
import '../services/app_storage.dart';
import '../ui/app_shell.dart';
import '../ui/dialogs/class_picker_sheet.dart';
import '../ui/dialogs/confirm_dialog.dart';
import '../ui/dialogs/csv_import_dialog.dart';
import '../ui/dialogs/score_detail_dialog.dart';
import '../ui/dialogs/score_grid_dialog.dart';
import '../ui/dialogs/student_form_dialog.dart';
import '../ui/pages/login_page.dart';
import '../ui/pages/report_card_page.dart';

/// 界面截图采集模式（仅用于课程设计报告素材制作）。
///
/// 启动方式（独立入口，不会影响生产构建）：
///   flutter run -d windows --release -t lib/capture_main.dart
///       --dart-define=SHOT_DIR=D:/report_assets/shots
///
/// 该模式不修改任何业务代码，按固定脚本依次打开各页面与弹窗，
/// 通过 RepaintBoundary 的渲染接口导出 PNG，截图与真实界面完全一致。
///
/// 双端兼容：Windows 默认写入工程的 report_assets/shots；
/// Android 没有可写的当前目录，改写到应用私有目录 `files/shots`，
/// 并在采集完成后保持应用运行（不调用 exit 强杀进程）。
class CaptureApp extends StatelessWidget {
  const CaptureApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        // 采集模式使用内存写入器，避免把截图脚本选择的临时主题写进真实配置。
        ChangeNotifierProvider(
          create: (_) => SettingsProvider(writer: (_, __) async {}),
        ),
        ChangeNotifierProvider(create: (_) => StudentProvider()),
        ChangeNotifierProvider(create: (_) => AuthProvider()..forceSignIn()),
      ],
      child: const _CaptureShell(),
    );
  }
}

class _CaptureShell extends StatefulWidget {
  const _CaptureShell();

  @override
  State<_CaptureShell> createState() => _CaptureShellState();
}

class _CaptureShellState extends State<_CaptureShell> {
  /// `--dart-define=SHOT_DIR=...` 或环境变量 `SHOT_DIR` 指定的截图目录
  /// （为空时使用平台默认目录）。
  static final String _shotDirOverride =
      Platform.environment['SHOT_DIR'] ??
      const String.fromEnvironment('SHOT_DIR');

  /// `--dart-define=SHOT_CANVAS=411x891` 或环境变量 `SHOT_CANVAS`
  /// 可把采集画布切到手机逻辑尺寸，用于在同一台 Windows 机器上采集 Android 布局截图。
  static final String _canvasOverride =
      Platform.environment['SHOT_CANVAS'] ??
      const String.fromEnvironment('SHOT_CANVAS');

  final GlobalKey _boundaryKey = GlobalKey();
  final GlobalKey<AppShellState> _shellKey = GlobalKey<AppShellState>();
  final GlobalKey<NavigatorState> _navKey = GlobalKey<NavigatorState>();
  int _counter = 0;

  /// 固定的采集画布逻辑尺寸（默认对应 1424×861 客户端区域，2 倍导出为 2848×1722）。
  static final Size _canvas = _parseCanvas(_canvasOverride);

  static Size _parseCanvas(String raw) {
    if (raw.isNotEmpty) {
      final parts = raw.split('x');
      if (parts.length == 2) {
        final width = double.tryParse(parts[0]);
        final height = double.tryParse(parts[1]);
        if (width != null && height != null && width > 200 && height > 200) {
          return Size(width, height);
        }
      }
    }
    return const Size(1424, 861);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _run());
  }

  Future<void> _wait([int ms = 1100]) =>
      Future<void>.delayed(Duration(milliseconds: ms));

  /// 把悬停位置移到画布左上角的空白区，避免鼠标停留产生的 tooltip
  /// 被拍进截图（例如课程列表的「编辑课程」提示）。
  Future<void> _hoverAway() async {
    GestureBinding.instance.handlePointerEvent(
      PointerHoverEvent(
        position: const Offset(6, 6),
        kind: PointerDeviceKind.mouse,
      ),
    );
    await _wait(260);
  }

  /// 向页面发送滚轮事件，把目标卡片滚进可视区。
  /// 仅采集脚本使用，不改变任何业务逻辑。
  Future<void> _scrollBy(double dy, {int times = 1}) async {
    const at = Offset(700, 470);
    final binding = GestureBinding.instance;
    for (var i = 0; i < times; i++) {
      binding.handlePointerEvent(
        PointerHoverEvent(position: at, kind: PointerDeviceKind.mouse),
      );
      binding.handlePointerEvent(
        PointerScrollEvent(
          position: at,
          scrollDelta: Offset(0, dy),
          kind: PointerDeviceKind.mouse,
        ),
      );
      await _wait(130);
    }
    await _wait(340);
  }

  /// 截图输出目录：桌面端默认 `report_assets/shots`；
  /// 移动端没有可写的当前工作目录，默认写到应用私有目录 `files/shots`。
  Future<Directory> _resolveShotDir() async {
    if (_shotDirOverride.isNotEmpty) return Directory(_shotDirOverride);
    if (AppStorage.isMobile) {
      final base = await AppStorage.mobileRoot();
      return Directory(p.join(base.path, 'shots'));
    }
    return Directory(p.join('report_assets', 'shots'));
  }

  Future<void> _shot(String name) async {
    await _hoverAway();
    await _wait();
    final boundary =
        _boundaryKey.currentContext?.findRenderObject()
            as RenderRepaintBoundary?;
    if (boundary == null) {
      debugPrint('capture failed: boundary not found');
      return;
    }
    final image = await boundary.toImage(pixelRatio: 2.0);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    // 及时释放 2 倍分辨率的整窗位图，避免连续截图时内存持续增长。
    image.dispose();
    if (byteData == null) return;
    final dir = await _resolveShotDir();
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    _counter++;
    final fileName = '${_counter.toString().padLeft(2, '0')}_$name.png';
    final file = File(p.join(dir.path, fileName));
    await file.writeAsBytes(byteData.buffer.asUint8List(), flush: true);
    await _log('captured: ${file.path}');
    debugPrint('captured: ${file.path}');
  }

  /// 采集主流程的包装：记录日志，并保证桌面端无论成功或异常都会 exit(0)。
  ///
  /// 截图脚本属于开发工具，最怕“窗口停在桌面不退出”；
  /// 这里统一用 try/finally 兜底，同时把每一步写入 `_capture_log.txt`，
  /// 便于排查某一状态卡住的问题。
  Future<void> _run() async {
    try {
      await _log('capture start');
      await _runSteps();
      await _log('capture finished');
    } catch (error, stack) {
      await _log('capture failed: $error\n$stack');
      debugPrint('capture failed: $error');
    } finally {
      if (!AppStorage.isMobile) {
        await _log('exit(0)');
        exit(0);
      } else {
        debugPrint('capture finished (mobile keeps running)');
      }
    }
  }

  /// 追加一行采集日志（写入截图目录，失败时静默忽略）。
  Future<void> _log(String message) async {
    try {
      final dir = await _resolveShotDir();
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      await File(p.join(dir.path, '_capture_log.txt')).writeAsString(
        '${DateTime.now().toIso8601String()} $message\n',
        mode: FileMode.append,
        flush: true,
      );
    } catch (_) {
      // 日志失败不影响采集
    }
  }

  Future<void> _runSteps() async {
    final provider = context.read<StudentProvider>();
    final settings = context.read<SettingsProvider>();
    final shell = _shellKey.currentState;
    await provider.initialize();
    await provider.selectClass(AppInfo.className);
    await settings.setThemeMode(ThemeMode.light);
    await settings.setThemeStyle(AppThemeStyle.classic);
    await _wait(1200);

    // 复位会写入本地设置的筛选状态，保证多次采集得到同一套画面
    // （及格线在上一轮采集结束时可能停留在 65 分）。
    await provider.setPassingLine(AppInfo.defaultPassingLine);
    provider.setFilter(StudentFilter.all);
    provider.setQuery('');
    await _wait(300);

    // 0. 登录页（轻量身份入口，登录后才进入主界面）
    _navKey.currentState?.push(
      MaterialPageRoute<void>(
        builder: (_) => const LoginPage(),
        fullscreenDialog: true,
      ),
    );
    await _wait(900);
    await _shot('login');
    _navKey.currentState?.pop();
    await _wait(600);

    // 1. 数据概览
    await _shot('dashboard');

    // 1.1 班级对比（向下滚动露出 9 个班级卡片）
    await _scrollBy(300, times: 3);
    await _shot('dashboard_classes');
    await _scrollBy(-300, times: 3);

    // 1.2 班级切换面板（9 个班级列表）
    unawaited(showClassPickerSheet(_navKey.currentContext!));
    await _shot('class_picker');
    _navKey.currentState?.pop();
    await _wait(500);

    // 2. 学生管理列表
    shell?.goTo(1);
    await _shot('students');

    // 3. 优秀筛选
    provider.setFilter(StudentFilter.excellent);
    await _shot('students_filter_excellent');
    provider.setFilter(StudentFilter.all);

    // 4. 关键字搜索
    provider.setQuery('李');
    await _shot('students_search');
    provider.setQuery('');

    // 5. 新增学生表单（预填示例数据）
    final courses = provider.courses;
    final sampleScores = <double>[88.0, 91.5, 84.0, 79.5, 93.0];
    unawaited(
      showDialog<bool>(
        context: _navKey.currentContext!,
        barrierDismissible: false,
        builder: (_) => StudentFormDialog(
          prefillStudent: const Student(
            studentNo: '20230309430313',
            name: '许清和',
            age: 20,
            className: '23人工智能2班',
          ),
          prefillScores: {
            for (var i = 0; i < courses.length; i++)
              courses[i].id: sampleScores[i % sampleScores.length],
          },
        ),
      ),
    );
    await _shot('add_dialog');
    // 表单较长，底部“实时预览”在首屏之外，向下滚动后再补一张，
    // 让平均分 / 学分加权 / 等级三项预览值进入画面。
    await _scrollBy(150, times: 3);
    await _shot('add_dialog_preview');
    await _scrollBy(-150, times: 3);
    _navKey.currentState?.pop();
    await _wait(400);

    // 6. 表单校验提示
    unawaited(
      showDialog<bool>(
        context: _navKey.currentContext!,
        barrierDismissible: false,
        builder: (_) => const StudentFormDialog(autoValidate: true),
      ),
    );
    await _shot('form_validation');
    _navKey.currentState?.pop();
    await _wait(400);

    // 7. 编辑表单
    final first = provider.analyses.first;
    unawaited(
      showDialog<bool>(
        context: _navKey.currentContext!,
        barrierDismissible: false,
        builder: (_) => StudentFormDialog(initial: first),
      ),
    );
    await _shot('edit_dialog');
    _navKey.currentState?.pop();
    await _wait(400);

    // 8. 删除确认
    unawaited(
      showDialog<bool>(
        context: _navKey.currentContext!,
        builder: (_) => ConfirmDialog(
          title: '删除学生记录',
          message:
              '确定要删除 ${first.student.name}（${first.student.studentNo}）吗？\n'
              '删除后该学生的全部成绩记录将一并从本地数据库中移除，可通过提示条中的“撤销”恢复。',
          confirmText: '删除',
          danger: true,
          icon: Icons.delete_outline_rounded,
        ),
      ),
    );
    await _shot('delete_confirm');
    _navKey.currentState?.pop();
    await _wait(400);

    // 9. 成绩详情
    unawaited(
      showDialog<bool>(
        context: _navKey.currentContext!,
        builder: (_) => ScoreDetailDialog(analysis: first),
      ),
    );
    await _shot('student_detail');
    _navKey.currentState?.pop();
    await _wait(400);

    // 10. 成绩分析
    shell?.goTo(2);
    await _shot('analysis');

    // 11-13. 智能分析三个标签
    shell?.goTo(3);
    await _wait(400);
    shell?.setAiTab(0);
    await _shot('ai_trend');
    shell?.setAiTab(1);
    await _shot('ai_risk');
    shell?.setAiTab(2);
    await _shot('ai_weakness');

    // 14. 设置页（及格线 60）。第 6 个导航项加入后，设置索引由 4 变为 5。
    shell?.goTo(5);
    await _shot('settings');

    // 15. CSV 导入对话框（先导出一份成绩单，确保目录中有文件）
    await provider.exportCsv();
    await _wait(500);
    unawaited(showCsvImportDialog(_navKey.currentContext!));
    await _shot('csv_import');
    _navKey.currentState?.pop();
    await _wait(400);

    // 16. 及格线调整为 65
    await provider.setPassingLine(65);
    // 设置页较长，及格线卡片在下方，先滚动到可视区再截图，
    // 让滑块与「当前 65 分」同时入镜。
    await _scrollBy(150, times: 4);
    await _shot('settings_65');
    await _scrollBy(-150, times: 4);

    // 17. 返回概览，观察及格线变化后的统计
    shell?.goTo(0);
    await _shot('dashboard_65');

    // 17.1 及格线 65 下的不及格名单（应为 2 人），与 60 分状态形成对照
    shell?.goTo(1);
    provider.setFilter(StudentFilter.fail);
    await _shot('students_65_fail');
    provider.setFilter(StudentFilter.all);

    await provider.setPassingLine(60);
    shell?.goTo(1);
    await _shot('students_60');

    // 18 之后的 3 个新增状态（第三轮功能：课程与考试管理 / 批量录入 / 成绩单）。
    // 19. 课程与考试管理页
    shell?.goTo(4);
    await _shot('manage');

    // 20. 班级批量录入对话框
    unawaited(
      showDialog<void>(
        context: _navKey.currentContext!,
        barrierDismissible: false,
        builder: (_) => const ScoreGridDialog(),
      ),
    );
    await _shot('batch_entry');
    _navKey.currentState?.pop();
    await _wait(400);

    // 21. 学生成绩单（A4 预览 + PNG/PDF 导出入口）
    unawaited(showReportCardDialog(_navKey.currentContext!, analysis: first));
    await _shot('report_card');
    _navKey.currentState?.pop();
    await _wait(400);

    // 22. 浅紫配色（丁香紫）：关键页面各采一张，和浅蓝形成直接对照。
    await settings.setThemeMode(ThemeMode.light);
    await settings.setThemeStyle(AppThemeStyle.lilac);
    await _wait(600);
    shell?.goTo(0);
    await _shot('lilac_dashboard');
    shell?.goTo(1);
    await _shot('lilac_students');
    shell?.goTo(3);
    shell?.setAiTab(1);
    await _shot('lilac_ai_risk');
    shell?.goTo(5);
    await _shot('lilac_settings');

    // 23. 浅杏配色（奶油杏桃）：新增的暖色浅色主题。
    await settings.setThemeStyle(AppThemeStyle.apricot);
    await _wait(600);
    shell?.goTo(0);
    await _shot('apricot_dashboard');
    shell?.goTo(5);
    await _shot('apricot_settings');

    // 23.5 浅蓝色系（晴空蓝）
    await settings.setThemeStyle(AppThemeStyle.azure);
    await _wait(600);
    shell?.goTo(0);
    await _shot('azure_dashboard');

    // 24. 靛蓝色系（经典原版视觉）：v4.0.0 的珍珠白 + 靛蓝青绿工作台。
    await settings.setThemeStyle(AppThemeStyle.classic);
    await _wait(600);
    shell?.goTo(0);
    await _shot('classic_dashboard');
    shell?.goTo(5);
    await _shot('classic_settings');

    // 25. 四套配色的深色版本：每套各采概览与设置页。
    await settings.setThemeMode(ThemeMode.dark);
    for (final style in AppThemeStyle.values) {
      await settings.setThemeStyle(style);
      await _wait(600);
      shell?.goTo(0);
      await _shot('dark_${style.key}_dashboard');
      shell?.goTo(5);
      await _shot('dark_${style.key}_settings');
    }

    // 复位到默认浅蓝浅色，避免采集结束后应用停留在演示状态。
    await settings.setThemeMode(ThemeMode.light);
    await settings.setThemeStyle(AppThemeStyle.classic);
    await _wait(200);
  }

  @override
  Widget build(BuildContext context) {
    // 与生产入口一致：主题完全由 SettingsProvider 驱动，
    // 这样截图里的「当前配色 / 明暗」标签和实际界面不会错位。
    final settings = context.watch<SettingsProvider>();
    return MaterialApp(
      navigatorKey: _navKey,
      debugShowCheckedModeBanner: false,
      title: '学生成绩管理系统',
      theme: AppTheme.light(style: settings.themeStyle),
      darkTheme: AppTheme.dark(style: settings.themeStyle),
      themeMode: settings.themeMode,
      // 固定采集画布：不同机器/DPI 下窗口像素尺寸不同，若直接截整窗，
      // 同一页面的版式会随分辨率漂移，报告里图表比例就不一致。
      // 这里把整棵子树（含 Navigator 与弹窗）约束到固定逻辑尺寸后再截。
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(size: _canvas),
        child: Center(
          child: RepaintBoundary(
            key: _boundaryKey,
            child: SizedBox(
              width: _canvas.width,
              height: _canvas.height,
              child: child ?? const SizedBox.shrink(),
            ),
          ),
        ),
      ),
      home: AppShell(key: _shellKey),
    );
  }
}
