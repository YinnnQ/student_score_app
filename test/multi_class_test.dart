import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:student_score_app/core/app_info.dart';
import 'package:student_score_app/core/app_theme.dart';
import 'package:student_score_app/data/database_service.dart';
import 'package:student_score_app/data/seed_data.dart';
import 'package:student_score_app/models/entities.dart';
import 'package:student_score_app/providers/student_provider.dart';
import 'package:student_score_app/ui/dialogs/batch_transfer_dialog.dart';
import 'package:student_score_app/ui/dialogs/class_manage_dialog.dart';
import 'package:student_score_app/ui/dialogs/class_picker_sheet.dart';
import 'package:student_score_app/ui/widgets/class_selector.dart';

/// 多班级回归测试：切换范围、班级 CRUD、持久化与顶栏选择器。
void main() {
  late Directory dir;
  late StudentProvider provider;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    dir = Directory(
      p.join('test_tmp', 'classes_${DateTime.now().microsecondsSinceEpoch}'),
    );
    await dir.create(recursive: true);
    await DatabaseService.instance.close();
    await DatabaseService.instance.init(
      overridePath: p.join(dir.path, 'test.db'),
    );
    provider = StudentProvider();
    await provider.initialize();
    await provider.selectClass(AppInfo.className);
  });

  tearDown(() async {
    if (provider.classes.any((item) => item.name == AppInfo.className)) {
      await provider.selectClass(AppInfo.className);
    }
    await DatabaseService.instance.close();
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  test('演示数据包含九个班级，默认查看 23人工智能2班', () {
    expect(provider.classNames, [
      '23人工智能1班',
      '23人工智能2班',
      '23人工智能3班',
      '23软件工程1班',
      '23软件工程2班',
      '23软件工程3班',
      '23大数据1班',
      '23大数据2班',
      '23大数据3班',
    ]);
    expect(provider.selectedClassName, '23人工智能2班');
    expect(provider.studentCountOfClass('23人工智能1班'), 48);
    expect(provider.studentCountOfClass('23人工智能2班'), 48);
    expect(provider.studentCountOfClass('23大数据1班'), 48);
    expect(provider.students, hasLength(48));
    expect(provider.analyses, hasLength(48));
  });

  test('切换班级后学生、统计与趋势只针对当前班级', () async {
    final class2Average = provider.stats.average;
    await provider.selectClass('23人工智能1班');
    expect(provider.selectedClassName, '23人工智能1班');
    expect(provider.students, hasLength(48));
    expect(provider.analyses, hasLength(48));
    expect(provider.stats.total, 48);
    expect(provider.studentCountOfClass('23人工智能2班'), 48);
    expect(provider.stats.average, isNot(closeTo(class2Average, 0.001)));
    expect(provider.classExamHistory, hasLength(3));
    expect(provider.courseStats, hasLength(8));
  });

  test('九个班都有汇总，概览班级对比卡使用同一口径', () {
    expect(provider.classStatsByName, hasLength(9));
    for (final name in provider.classNames) {
      expect(provider.classStatsByName[name]!.total, 48, reason: name);
    }
    expect(
      provider.classStatsByName['23人工智能2班']!.average,
      closeTo(84.12, 0.01),
    );
    expect(provider.classStatsByName['23人工智能2班']!.passRate, closeTo(97.92, 0.01));
  });

  test('批量转班只改所属班级并保留成绩，转空后自动切到目标班', () async {
    final source = '23人工智能1班';
    final target = '23人工智能2班';
    await provider.selectClass(source);
    final sourceBefore = provider.students
        .where((student) => student.className == source)
        .toList(growable: false);
    expect(sourceBefore, hasLength(48));
    final targetBefore = provider.studentCountOfClass(target);
    final sampleId = sourceBefore.first.id!;
    final sampleScore = provider
        .byStudentNo(sourceBefore.first.studentNo)!
        .currentScores
        .values
        .first;

    await provider.moveStudentsToClass(
      sourceClassName: source,
      studentIds: [sampleId],
      targetClassName: target,
    );
    expect(provider.studentCountOfClass(source), 47);
    expect(provider.studentCountOfClass(target), targetBefore + 1);
    expect(provider.selectedClassName, source);
    expect(provider.byStudentNo(sourceBefore.first.studentNo), isNull);

    final movedAll = await provider.moveStudentsToClass(
      sourceClassName: source,
      studentIds: provider.students.map((student) => student.id!).toList(),
      targetClassName: target,
    );
    expect(movedAll, 47);
    expect(provider.studentCountOfClass(source), 0);
    expect(provider.studentCountOfClass(target), targetBefore + 48);
    expect(provider.selectedClassName, target);
    final restored = provider.byStudentNo(sourceBefore.first.studentNo);
    expect(restored, isNotNull);
    expect(restored!.currentScores.values.first, sampleScore);
  });

  test('可以新增空班级并直接录入该班学生', () async {
    await provider.addClass('23人工智能4班');
    expect(provider.selectedClassName, '23人工智能4班');
    expect(provider.students, isEmpty);
    expect(provider.analyses, isEmpty);
    expect(provider.classNames, contains('23人工智能4班'));

    final exam = provider.currentExam;
    expect(exam, isNotNull);
    final scores = <int, double>{
      for (final course in provider.courses) course.id: 86.0,
    };
    await provider.addStudent(
      student: const Student(
        studentNo: '20230309439901',
        name: '新同学',
        age: 20,
        className: '23人工智能4班',
      ),
      scores: scores,
    );
    expect(provider.students, hasLength(1));
    expect(provider.analyses, hasLength(1));
    expect(provider.analyses.single.student.className, '23人工智能4班');
  });

  test('重命名班级会同步迁移学生并保持当前选择', () async {
    await provider.selectClass('23人工智能1班');
    await provider.renameClass('23人工智能1班', '23人工智能1班（实验）');
    expect(provider.selectedClassName, '23人工智能1班（实验）');
    expect(provider.classNames, isNot(contains('23人工智能1班')));
    expect(provider.classNames, contains('23人工智能1班（实验）'));
    expect(provider.students, hasLength(48));
    expect(
      provider.students.every((student) => student.className == '23人工智能1班（实验）'),
      isTrue,
    );
  });

  test('有学生的班级拒绝删除，空班级可以删除', () async {
    await expectLater(
      provider.deleteClass('23人工智能2班'),
      throwsA(isA<AppException>()),
    );
    expect(provider.classNames, contains('23人工智能2班'));

    await provider.addClass('临时空班');
    await provider.deleteClass('临时空班');
    expect(provider.classNames, isNot(contains('临时空班')));
  });

  test('班级选择写入本机设置，重新初始化后保持', () async {
    await provider.selectClass('23大数据1班');
    final next = StudentProvider();
    await next.initialize();
    expect(next.selectedClassName, '23大数据1班');
    expect(next.students, hasLength(48));
    await next.selectClass(AppInfo.className);
  });

  test('旧版单班级演示库升级后自动补充多班级演示数据', () async {
    final path = p.join(dir.path, 'test.db');
    await DatabaseService.instance.close();
    final raw = await databaseFactory.openDatabase(path);
    await raw.delete('scores');
    await raw.delete('students');
    await raw.delete('classes');
    for (var i = 48; i < 60; i++) {
      final student = kSeedStudents[i];
      final id = await raw.insert('students', {
        'student_no': student.no,
        'name': student.name,
        'age': student.age,
        'class_name': student.className,
        'created_at': '2026-09-01 08:00:00',
      });
      final courses = await raw.query('courses', orderBy: 'sort_order, id');
      final exams = await raw.query('exams', orderBy: 'seq, id');
      for (var e = 0; e < kSeedScores[i].length; e++) {
        for (var c = 0; c < kSeedScores[i][e].length; c++) {
          await raw.insert('scores', {
            'student_id': id,
            'course_id': courses[c]['id'],
            'exam_id': exams[e]['id'],
            'score': kSeedScores[i][e][c],
          });
        }
      }
    }
    await raw.execute('PRAGMA user_version = 2');
    await raw.close();

    await DatabaseService.instance.init(overridePath: path);
    final snapshot = await DatabaseService.instance.loadSnapshot();
    expect(snapshot.classes.map((item) => item.name), [
      '23人工智能1班',
      '23人工智能2班',
      '23人工智能3班',
      '23软件工程1班',
      '23软件工程2班',
      '23软件工程3班',
      '23大数据1班',
      '23大数据2班',
      '23大数据3班',
    ]);
    expect(snapshot.students, hasLength(432));
    for (final name in kSeedClasses) {
      expect(
        snapshot.students.where((s) => s.className == name),
        hasLength(48),
        reason: name,
      );
    }
  });

  testWidgets('顶栏班级选择器可展开并切换班级', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChangeNotifierProvider<StudentProvider>.value(
        value: provider,
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const Scaffold(
            body: Center(child: ClassSelector(compact: true)),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    expect(find.text('23人工智能2班'), findsOneWidget);
    await tester.tap(find.text('23人工智能2班'));
    await tester.pumpAndSettle();
    expect(find.text('23人工智能1班'), findsOneWidget);
    await tester.tap(find.text('23人工智能1班'));
    await tester.pumpAndSettle();
    expect(provider.selectedClassName, '23人工智能1班');
    await tester.pumpAndSettle();
    expect(find.text('23人工智能1班'), findsOneWidget);
  });

  testWidgets('侧边栏品牌卡内的班级选择器显示班级、人数与班级总数', (tester) async {
    tester.view.physicalSize = const Size(900, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChangeNotifierProvider<StudentProvider>.value(
        value: provider,
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const Scaffold(
            body: Center(
              child: SizedBox(width: 236, child: ClassSelector(inline: true)),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('当前班级'), findsOneWidget);
    expect(find.text('9 个班'), findsOneWidget);
    expect(find.text('23人工智能2班'), findsOneWidget);
    expect(find.text('48 人'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Android 班级切换底部弹层可选择班级', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChangeNotifierProvider<StudentProvider>.value(
        value: provider,
        child: MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: FilledButton(
                  onPressed: () => showClassPickerSheet(context),
                  child: const Text('打开班级'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('打开班级'));
    await tester.pumpAndSettle();
    expect(find.text('切换班级'), findsOneWidget);
    expect(find.text('23人工智能1班'), findsOneWidget);
    expect(find.text('48 名学生'), findsWidgets);
    await tester.tap(find.text('23人工智能1班'));
    await tester.pumpAndSettle();
    expect(provider.selectedClassName, '23人工智能1班');
    expect(find.text('切换班级'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('小屏 9 个班级的底部选择可滚动且不溢出', (tester) async {
    tester.view.physicalSize = const Size(390, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChangeNotifierProvider<StudentProvider>.value(
        value: provider,
        child: MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: FilledButton(
                  onPressed: () => showClassPickerSheet(context),
                  child: const Text('打开班级'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('打开班级'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('切换班级'), findsOneWidget);
    // 列表区域可滚动，滚到底部仍能看到最后一个班。
    await tester.drag(find.byType(ListView).first, const Offset(0, -260));
    await tester.pumpAndSettle();
    expect(find.text('23大数据2班'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('批量转班对话框在 360 宽下列出全部学生且无溢出', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChangeNotifierProvider<StudentProvider>.value(
        value: provider,
        child: MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: FilledButton(
                  onPressed: () => showBatchTransferDialog(
                    context,
                    sourceClassName: '23人工智能2班',
                  ),
                  child: const Text('批量转班'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('批量转班'));
    await tester.pumpAndSettle();
    expect(find.text('批量转班'), findsWidgets);
    expect(find.text('23人工智能2班 · 48 名学生'), findsOneWidget);
    expect(find.text('取消全选'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('班级管理对话框在 360 宽下无溢出', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChangeNotifierProvider<StudentProvider>.value(
        value: provider,
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const Scaffold(body: ClassManageDialog()),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('班级管理'), findsOneWidget);
    expect(find.text('新增班级'), findsOneWidget);
    expect(find.text('23人工智能1班'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
