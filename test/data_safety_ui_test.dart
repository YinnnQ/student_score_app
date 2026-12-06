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
import 'package:student_score_app/services/export_service.dart';
import 'package:student_score_app/ui/pages/settings_page.dart';
import 'package:student_score_app/ui/pages/students_page.dart';

class _FailingBackupProvider extends StudentProvider {
  @override
  Future<String> createBackup() =>
      Future<String>.error(const AppException('模拟写入失败'));
}

/// 只替换备份入口，真实页面读取已初始化 Provider 的只读状态和实际备份文件。
/// 数据层完整恢复链路由普通异步测试单独覆盖，避免 widget 测试时钟干扰 SQLite。
class _RecordingBackupProvider extends StudentProvider {
  _RecordingBackupProvider(this.source, this.originalPath, this.safetyPath);

  final StudentProvider source;
  final String originalPath;
  final String safetyPath;
  final operations = <String>[];

  @override
  get analyses => source.analyses;
  @override
  get courses => source.courses;
  @override
  get exams => source.exams;
  @override
  get currentExam => source.currentExam;
  @override
  get passingLine => source.passingLine;
  @override
  get dataPath => source.dataPath;
  @override
  get exportDirectory => source.exportDirectory;

  @override
  Future<List<BackupFileInfo>> listBackups() {
    operations.add('list');
    return Future.value([
      BackupFileInfo(
        path: originalPath,
        modified: DateTime(2026, 12, 3, 23, 0),
        size: 1024,
        studentCount: 12,
        courseCount: 5,
        examCount: 3,
        scoreCount: 180,
      ),
    ]);
  }

  @override
  Future<BackupFileInfo> inspectBackup(String path) {
    operations.add('inspect');
    return Future.value(
      BackupFileInfo(
        path: path,
        modified: DateTime(2026, 12, 3, 23, 0),
        size: 1024,
        studentCount: 12,
        courseCount: 5,
        examCount: 3,
        scoreCount: 180,
      ),
    );
  }

  @override
  Future<String?> latestBackupPath() {
    operations.add('select');
    return Future.value(originalPath);
  }

  @override
  Future<String> createBackup() {
    operations.add('backup');
    // 同步写入仅用于隔离 Flutter 测试时钟；真实异步写入由数据测试覆盖。
    File(safetyPath).writeAsStringSync('安全备份', flush: true);
    return Future.value(safetyPath);
  }

  @override
  Future<String> restoreBackupFromPath(String path) {
    operations.add('restore:$path');
    return Future.value(path);
  }
}

void main() {
  late Directory tempDir;
  late StudentProvider provider;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    tempDir = Directory(
      p.join('test_tmp', 'safety_ui_${DateTime.now().microsecondsSinceEpoch}'),
    );
    await tempDir.create(recursive: true);
    ExportService.overrideDirectory(p.join(tempDir.path, 'export'));
    await DatabaseService.instance.close();
    await DatabaseService.instance.init(
      overridePath: p.join(tempDir.path, 'test.db'),
    );
    provider = StudentProvider();
    await provider.initialize();
  });

  tearDown(() async {
    ExportService.overrideDirectory(null);
    await DatabaseService.instance.close();
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  Widget wrap(Widget child, {bool dark = false}) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<StudentProvider>.value(value: provider),
        ChangeNotifierProvider<SettingsProvider>(
          create: (_) => SettingsProvider(),
        ),
      ],
      child: MaterialApp(
        theme: dark ? AppTheme.dark() : AppTheme.light(),
        home: Scaffold(body: child),
      ),
    );
  }

  void setSize(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  testWidgets('最近备份恢复先固定来源并自动保留当前数据', (tester) async {
    final exportDir = Directory(p.join(tempDir.path, 'export'))
      ..createSync(recursive: true);
    final original = p.join(exportDir.path, '备份_original.json');
    final safety = p.join(exportDir.path, '备份_safety.json');
    File(original).writeAsStringSync('原始备份', flush: true);
    final recording = _RecordingBackupProvider(provider, original, safety);
    provider = recording;

    setSize(tester, const Size(1100, 900));
    await tester.pumpWidget(wrap(const SettingsPage()));
    await tester.ensureVisible(find.text('备份中心 / 恢复'));
    await tester.tap(find.text('备份中心 / 恢复'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('备份中心'), findsOneWidget);
    expect(find.text('12 学生 · 5 课程 · 3 考试 · 180 成绩 · 1.0 KB'), findsOneWidget);
    await tester.tap(find.text('2026-12-03 23:00:00'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('备份并恢复'), findsOneWidget);
    await tester.tap(find.text('备份并恢复'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(recording.operations, ['list', 'backup', 'restore:$original']);
    expect(tester.takeException(), isNull);
    expect(File(original).readAsStringSync(), '原始备份');
    expect(File(safety).readAsStringSync(), '安全备份');
    expect(find.textContaining('恢复前安全备份'), findsOneWidget);
  });

  testWidgets('安全备份失败时清空操作不会触碰原数据', (tester) async {
    await tester.runAsync(() async {
      provider = _FailingBackupProvider();
      await provider.initialize();
    });
    final originalNumbers = provider.students
        .map((student) => student.studentNo)
        .toList();

    setSize(tester, const Size(1100, 900));
    await tester.pumpWidget(wrap(const SettingsPage()));
    await tester.ensureVisible(find.text('清空全部学生'));
    await tester.tap(find.text('清空全部学生'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('备份并清空'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(
      provider.students.map((student) => student.studentNo),
      originalNumbers,
    );
    final snapshot = await tester.runAsync(
      DatabaseService.instance.loadSnapshot,
    );
    expect(snapshot!.students, hasLength(432));
    expect(find.textContaining('清空已取消：安全备份失败'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('移动卡片将未录课程显示为中性短横线而不是零分', (tester) async {
    final result = await tester.runAsync(
      () => provider.importCsv(
        content:
            '学号,姓名,年龄,班级,高等数学,大学英语,程序设计基础,数据结构,人工智能导论\n'
            'PARTIAL001,部分成绩,20,测试班,88,,,,',
        overwrite: false,
      ),
    );
    expect(result!.inserted, 1);
    await tester.runAsync(() => provider.selectClass('测试班'));
    provider.setQuery('PARTIAL001');

    setSize(tester, const Size(390, 844));
    await tester.pumpWidget(wrap(const StudentsPage()));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('高数 88.0'), findsOneWidget);
    expect(find.text('英语 —'), findsOneWidget);
    expect(find.text('英语 0.0'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('设置页深浅色与 1.5 倍字体均无布局异常', (tester) async {
    for (final dark in [false, true]) {
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      try {
        setSize(tester, const Size(360, 800));
        await tester.pumpWidget(wrap(const SettingsPage(), dark: dark));
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.text('数据管理'), findsOneWidget);
        expect(find.text('及格线设置'), findsOneWidget);
        expect(tester.takeException(), isNull);
      } finally {
        tester.platformDispatcher.clearTextScaleFactorTestValue();
      }
    }
  });
}
