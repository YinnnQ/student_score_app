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
import 'package:student_score_app/ui/dialogs/score_grid_dialog.dart';
import 'package:student_score_app/ui/pages/manage_page.dart';

/// 课程与考试管理页、班级批量录入对话框的界面冒烟测试。
void main() {
  late Directory dir;
  late StudentProvider provider;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    dir = Directory(
      p.join('test_tmp', 'manage_ui_${DateTime.now().microsecondsSinceEpoch}'),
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
        home: Scaffold(body: child),
      ),
    );
  }

  testWidgets('课程与考试管理页渲染并支持删除确认与新增校验', (tester) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(wrap(const ManagePage()));
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.takeException(), isNull);

    expect(find.text('课程管理'), findsOneWidget);
    expect(find.text('考试管理'), findsOneWidget);
    expect(find.text('数据结构'), findsOneWidget);
    expect(find.text('期末考试'), findsWidgets);
    expect(find.text('当前'), findsOneWidget);

    // 删除课程：提示所有班级的级联影响（数据结构 432 人 × 3 场 = 1296 条）。
    await tester.tap(find.byTooltip('删除课程').at(3));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(
      find.textContaining('删除课程「数据结构」将同时删除所有班级中该课程的 1296 条成绩记录'),
      findsOneWidget,
    );
    await tester.tap(find.text('取消'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('课程管理'), findsOneWidget);

    // 新增课程：重名校验（不落库，仅前端预检）。
    await tester.tap(find.text('新增课程'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('编辑课程'), findsNothing);
    await tester.enterText(
      find.byKey(const ValueKey('manage-name-field')),
      '数据结构',
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('名称已存在'), findsOneWidget);
    await tester.tap(find.byTooltip('关闭'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
  });

  testWidgets('360×800 下课程与考试管理页无溢出', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(wrap(const ManagePage()));
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.takeException(), isNull);
    expect(find.text('课程管理'), findsOneWidget);
  });

  testWidgets('批量录入对话框显示网格、统计与非法成绩拦截', (tester) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      wrap(
        Builder(
          builder: (context) => Center(
            child: FilledButton(
              onPressed: () => showScoreGridDialog(context),
              child: const Text('打开批量录入'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('打开批量录入'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.takeException(), isNull);

    expect(find.textContaining('批量录入成绩 · 期末考试'), findsOneWidget);
    // 48 名学生 × 8 门课程 = 384 个单元格
    expect(find.byType(TextField), findsNWidgets(384));
    expect(find.text('应填 384 格 · 已填 384 格 · 修改 0 格'), findsOneWidget);

    final student = provider.students.first;
    final course = provider.courses.first;
    final firstCellKey = ValueKey('score-cell-${student.id}-${course.id}');
    final initial = provider.currentExamScores[student.id]![course.id]!;
    final next = initial == 88 ? 77 : 88;
    await tester.enterText(find.byKey(firstCellKey), '$next');
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('应填 384 格 · 已填 384 格 · 修改 1 格'), findsOneWidget);

    // 非法成绩：保存被拦截，提示行列位置。
    await tester.enterText(find.byKey(firstCellKey), '120');
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text('保存成绩'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('成绩超出范围'), findsOneWidget);
    // 对话框仍然打开（未保存）。
    expect(find.textContaining('批量录入成绩'), findsOneWidget);

    await tester.tap(find.text('取消'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('批量录入成绩'), findsNothing);
  });

  testWidgets('批量录入支持 Tab 键切换到下一格', (tester) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      wrap(
        Builder(
          builder: (context) => Center(
            child: FilledButton(
              onPressed: () => showScoreGridDialog(context),
              child: const Text('打开批量录入'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('打开批量录入'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    final student = provider.students.first;
    final firstCell = find.byKey(
      ValueKey('score-cell-${student.id}-${provider.courses.first.id}'),
    );
    final secondCell = find.byKey(
      ValueKey('score-cell-${student.id}-${provider.courses[1].id}'),
    );
    await tester.tap(firstCell);
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.widget<TextField>(firstCell).focusNode?.hasFocus, isTrue);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.widget<TextField>(secondCell).focusNode?.hasFocus, isTrue);
  });
}
