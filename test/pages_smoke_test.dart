import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:student_score_app/core/app_theme.dart';
import 'package:student_score_app/data/database_service.dart';
import 'package:student_score_app/providers/settings_provider.dart';
import 'package:student_score_app/providers/student_provider.dart';
import 'package:student_score_app/ui/pages/ai_analysis_page.dart';
import 'package:student_score_app/ui/pages/analysis_page.dart';
import 'package:student_score_app/ui/pages/dashboard_page.dart';
import 'package:student_score_app/ui/pages/settings_page.dart';
import 'package:student_score_app/ui/pages/students_page.dart';

/// 页面级冒烟测试：以 1440×900 桌面窗口尺寸渲染各页面，
/// 确认布局没有溢出异常（RenderFlex overflow / 未捕获异常）。
void main() {
  late Directory dir;
  late StudentProvider provider;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    dir = Directory(
      p.join('test_tmp', 'pages_${DateTime.now().microsecondsSinceEpoch}'),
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

  Future<void> pumpPage(WidgetTester tester, Widget page) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<StudentProvider>.value(value: provider),
          ChangeNotifierProvider<SettingsProvider>(
            create: (_) => SettingsProvider(),
          ),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          home: Scaffold(body: page),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pump(const Duration(milliseconds: 900));
  }

  /// 在 testWidgets 中执行真实数据库 I/O。
  ///
  /// widget 测试默认运行在 FakeAsync 时钟下，sqflite 的内部锁依赖计时器，
  /// 直接 `await provider.clearAllData()` 会死锁在事务上；必须放进
  /// [WidgetTester.runAsync] 让真实事件循环推进。
  Future<void> clearAllData(WidgetTester tester) async {
    await tester.runAsync(() async {
      await provider.clearAllData();
    });
  }

  testWidgets('数据概览页渲染正常', (tester) async {
    await pumpPage(
      tester,
      DashboardPage(
        onNavigate: (_) {},
        onOpenStudent: ({StudentFilter? filter, String? query}) {},
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('在册学生'), findsOneWidget);
    expect(find.text('班级对比'), findsOneWidget);
    expect(find.text('84.12'), findsWidgets);
    // 概览里不再出现统计公式或 R² 术语。
    expect(find.text('预测可信度'), findsOneWidget);
    expect(find.textContaining('R²'), findsNothing);
  });

  testWidgets('学生管理页渲染正常', (tester) async {
    await pumpPage(tester, const StudentsPage());
    expect(tester.takeException(), isNull);
    expect(find.text('共 48 人'), findsWidgets);
    expect(find.text('学生信息'), findsOneWidget);
  });

  testWidgets('成绩分析页渲染正常', (tester) async {
    await pumpPage(tester, const AnalysisPage());
    expect(tester.takeException(), isNull);
    expect(find.text('课程维度对比'), findsOneWidget);
    expect(find.text('成绩优秀榜'), findsOneWidget);
  });

  testWidgets('智能分析页三个标签均可渲染', (tester) async {
    await pumpPage(tester, const AiAnalysisPage());
    expect(tester.takeException(), isNull);
    expect(find.text('成绩趋势预测'), findsOneWidget);
    // 公式卡与三步说明都已移除，趋势页只保留结论条 + 图表。
    expect(find.text('怎么看这次预测'), findsNothing);
    expect(find.text('不用看公式，三步就能读懂'), findsNothing);
    expect(find.text('下次预计'), findsWidgets);
    expect(find.text('算法说明'), findsNothing);
    expect(find.textContaining('R²'), findsNothing);
    expect(find.textContaining('最小二乘'), findsNothing);
    await tester.tap(find.text('学业预警'));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.takeException(), isNull);
    expect(find.text('预警判定规则'), findsOneWidget);
    expect(find.text('风险因子分布'), findsOneWidget);
    expect(find.text('预警处置建议'), findsOneWidget);
    expect(find.textContaining('四因子'), findsNothing);
    await tester.tap(find.text('短板诊断'));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.takeException(), isNull);
    expect(find.text('短板判定规则'), findsOneWidget);
    expect(find.textContaining('Z-Score'), findsNothing);
  });

  testWidgets('系统设置页渲染正常', (tester) async {
    await pumpPage(tester, const SettingsPage());
    expect(tester.takeException(), isNull);
    expect(find.text('及格线设置'), findsOneWidget);
  });

  testWidgets('清空数据后概览页显示空态与操作入口', (tester) async {
    await clearAllData(tester);
    await pumpPage(
      tester,
      DashboardPage(
        onNavigate: (_) {},
        onOpenStudent: ({StudentFilter? filter, String? query}) {},
        onAdd: () {},
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('还没有学生数据'), findsOneWidget);
    expect(find.text('新增学生'), findsOneWidget);
    expect(find.text('重置演示数据'), findsOneWidget);
  });

  testWidgets('清空数据后分析页显示空态而不是空白', (tester) async {
    await clearAllData(tester);
    await pumpPage(tester, AnalysisPage(onAdd: () {}));
    expect(tester.takeException(), isNull);
    expect(find.text('暂无可分析的成绩数据'), findsOneWidget);
    expect(find.text('新增学生'), findsOneWidget);
  });

  testWidgets('清空数据后智能分析页显示空态', (tester) async {
    await clearAllData(tester);
    await pumpPage(tester, AiAnalysisPage(onAdd: () {}));
    expect(tester.takeException(), isNull);
    expect(find.text('暂无智能分析数据'), findsOneWidget);
    expect(find.text('重置演示数据'), findsOneWidget);
  });

  testWidgets('仅一次考试时智能分析趋势显示数据不足', (tester) async {
    provider.selectExam(provider.sortedExams.first.id);
    await pumpPage(tester, AiAnalysisPage(onAdd: () {}));
    expect(tester.takeException(), isNull);
    expect(find.text('数据不足，至少两次考试才能预测'), findsWidgets);
  });
}
