import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:student_score_app/core/app_theme.dart';
import 'package:student_score_app/data/database_service.dart';
import 'package:student_score_app/providers/settings_provider.dart';
import 'package:student_score_app/providers/student_provider.dart';
import 'package:student_score_app/ui/app_shell.dart';
import 'package:student_score_app/ui/dialogs/score_detail_dialog.dart';
import 'package:student_score_app/ui/pages/manage_page.dart';
import 'package:student_score_app/ui/responsive.dart';

/// 360×800（手机竖屏）与 800×360（手机横屏）响应式回归：
/// 覆盖 AppBar、学生页工具栏、五个页面与成绩详情弹窗，断言无 RenderFlex 溢出。
void main() {
  late Directory dir;
  late StudentProvider provider;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    dir = Directory(
      p.join('test_tmp', 'responsive_${DateTime.now().microsecondsSinceEpoch}'),
    );
    await dir.create(recursive: true);
    await DatabaseService.instance.close();
    await DatabaseService.instance.init(
      overridePath: p.join(dir.path, 'test.db'),
    );
    provider = StudentProvider();
    await provider.initialize();
  });

  tearDown(() async {
    await DatabaseService.instance.close();
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }
  });

  Widget wrap(Widget child) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<StudentProvider>.value(value: provider),
        ChangeNotifierProvider<SettingsProvider>(
          create: (_) => SettingsProvider(),
        ),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        home: child,
      ),
    );
  }

  Future<void> setSize(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
  }

  Future<void> pumpShell(WidgetTester tester, Size size) async {
    await setSize(tester, size);
    await tester.pumpWidget(wrap(const AppShell()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pump(const Duration(milliseconds: 900));
    expect(tester.takeException(), isNull);
  }

  Future<void> switchTab(WidgetTester tester, String label) async {
    final tab = find.bySemanticsLabel(label);
    expect(tab, findsOneWidget);
    await tester.tap(tab, warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.takeException(), isNull);
  }

  testWidgets('360×800 五个页面无溢出', (tester) async {
    await pumpShell(tester, const Size(360, 800));
    for (final label in ['学生管理', '成绩分析', '智能分析', '系统设置', '概览']) {
      await switchTab(tester, label);
    }
  });

  testWidgets('1424×861 桌面概览滚动到等高预警卡无溢出', (tester) async {
    await pumpShell(tester, const Size(1424, 861));
    await tester.ensureVisible(find.text('学业预警'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('学业预警'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('800×360 横屏五个页面无溢出', (tester) async {
    await pumpShell(tester, const Size(800, 360));
    for (final label in ['学生管理', '成绩分析', '智能分析', '系统设置', '概览']) {
      await switchTab(tester, label);
    }
  });

  testWidgets('360×800 与 800×360 成绩详情弹窗可滚动且无溢出', (tester) async {
    for (final size in [const Size(360, 800), const Size(800, 360)]) {
      await setSize(tester, size);
      await tester.pumpWidget(
        wrap(
          Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: FilledButton(
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (_) =>
                        ScoreDetailDialog(analysis: provider.analyses.first),
                  ),
                  child: const Text('打开详情'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('打开详情'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(tester.takeException(), isNull);
      expect(find.text('历次考试平均分趋势'), findsOneWidget);
      expect(find.textContaining('预测'), findsWidgets);
      await tester.tap(find.text('关闭').last);
      await tester.pump(const Duration(milliseconds: 600));
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('360×800 大字体（1.3 / 1.5 倍）五个页面无溢出', (tester) async {
    for (final scale in <double>[1.3, 1.5]) {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      try {
        await pumpShell(tester, const Size(360, 800));
        for (final label in ['学生管理', '成绩分析', '智能分析', '系统设置', '概览']) {
          await switchTab(tester, label);
          expect(tester.takeException(), isNull);
        }
      } finally {
        tester.platformDispatcher.clearTextScaleFactorTestValue();
      }
    }
  });

  testWidgets('360×800 课程与考试页改用移动行且无溢出', (tester) async {
    await setSize(tester, const Size(360, 800));
    await tester.pumpWidget(wrap(const Scaffold(body: ManagePage())));
    await tester.pump(const Duration(milliseconds: 900));
    expect(tester.takeException(), isNull);
    // 窄屏不应再渲染桌面表头，课程名完整可达。
    expect(find.text('参考人数'), findsNothing);
    expect(find.text('人工智能导论'), findsOneWidget);
    expect(find.text('期末考试'), findsWidgets);
  });

  testWidgets('窄屏按返回键回到概览而不是退出应用', (tester) async {
    await pumpShell(tester, const Size(360, 800));
    await switchTab(tester, '学生管理');
    expect(find.byKey(const ValueKey('mobile-nav-1-selected')), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('mobile-nav-0-selected')), findsOneWidget);
  });

  testWidgets('桌面端 Ctrl+B 打开批量录入', (tester) async {
    await pumpShell(tester, const Size(1280, 800));
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.textContaining('批量录入成绩'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('AppDialogFrame 支持 Esc 关闭', (tester) async {
    await setSize(tester, const Size(1280, 800));
    await tester.pumpWidget(
      wrap(
        Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => const AppDialogFrame(
                    header: Text('测试对话框'),
                    body: Text('内容'),
                  ),
                ),
                child: const Text('打开'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('打开'));
    await tester.pumpAndSettle();
    expect(find.text('测试对话框'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('测试对话框'), findsNothing);
  });
}
