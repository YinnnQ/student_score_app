import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:student_score_app/data/database_service.dart';
import 'package:student_score_app/providers/student_provider.dart';

/// 课程 / 考试管理 + 批量成绩录入（第三轮新增功能）的数据层回归测试。
void main() {
  late Directory tempDir;
  late String dbPath;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('score_manage_test_');
    dbPath = p.join(tempDir.path, 'test.db');
    await DatabaseService.instance.close();
  });

  tearDown(() async {
    await DatabaseService.instance.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  Future<StudentProvider> openProvider() async {
    await DatabaseService.instance.init(overridePath: dbPath);
    final provider = StudentProvider();
    await provider.initialize();
    return provider;
  }

  group('课程 CRUD', () {
    test('新增课程进入快照并按 sort_order 排序', () async {
      final db = DatabaseService.instance;
      await db.init(overridePath: dbPath);
      final id = await db.insertCourse(
        name: '嵌入式系统设计',
        credit: 3.5,
        sortOrder: 9,
      );
      final snapshot = await db.loadSnapshot();
      expect(snapshot.courses, hasLength(9));
      final added = snapshot.courses.firstWhere((course) => course.id == id);
      expect(added.name, '嵌入式系统设计');
      expect(added.credit, 3.5);
      expect(added.sortOrder, 9);
      expect(snapshot.courses.last.id, id);
    });

    test('课程名唯一冲突抛出 DuplicateNameException', () async {
      final db = DatabaseService.instance;
      await db.init(overridePath: dbPath);
      expect(
        () => db.insertCourse(name: '数据结构', credit: 3, sortOrder: 9),
        throwsA(isA<DuplicateNameException>()),
      );
      expect((await db.loadSnapshot()).courses, hasLength(8));
    });

    test('更新课程学分与排序，改名重复时拒绝', () async {
      final db = DatabaseService.instance;
      await db.init(overridePath: dbPath);
      final snapshot = await db.loadSnapshot();
      final dataStructure = snapshot.courses.firstWhere(
        (course) => course.name == '数据结构',
      );
      await db.updateCourse(
        id: dataStructure.id,
        name: '数据结构与算法',
        credit: 4.0,
        sortOrder: 8,
      );
      final updated = (await db.loadSnapshot()).courses.firstWhere(
        (course) => course.id == dataStructure.id,
      );
      expect(updated.name, '数据结构与算法');
      expect(updated.credit, 4.0);
      expect(updated.sortOrder, 8);
      expect(
        () => db.updateCourse(
          id: dataStructure.id,
          name: '高等数学',
          credit: 4.0,
          sortOrder: 8,
        ),
        throwsA(isA<DuplicateNameException>()),
      );
    });

    test('删除课程返回级联删除的成绩条数（432 人 × 3 场 = 1296）', () async {
      final db = DatabaseService.instance;
      await db.init(overridePath: dbPath);
      final snapshot = await db.loadSnapshot();
      final dataStructure = snapshot.courses.firstWhere(
        (course) => course.name == '数据结构',
      );
      final affected = await db.deleteCourse(dataStructure.id);
      expect(affected, 1296);
      final after = await db.loadSnapshot();
      expect(after.courses, hasLength(7));
      var total = 0;
      for (final byExam in after.scores.values) {
        for (final row in byExam.values) {
          total += row.length;
        }
      }
      expect(total, 10368 - 1296);
    });
  });

  group('考试 CRUD', () {
    test('新增考试进入快照', () async {
      final db = DatabaseService.instance;
      await db.init(overridePath: dbPath);
      final id = await db.insertExam(name: '补考', date: '2026-12-20', seq: 4);
      final snapshot = await db.loadSnapshot();
      expect(snapshot.exams, hasLength(4));
      final added = snapshot.exams.firstWhere((exam) => exam.id == id);
      expect(added.name, '补考');
      expect(added.date, '2026-12-20');
      expect(added.seq, 4);
    });

    test('考试名唯一冲突抛出 DuplicateNameException', () async {
      final db = DatabaseService.instance;
      await db.init(overridePath: dbPath);
      expect(
        () => db.insertExam(name: '期末考试', date: '2026-12-31', seq: 9),
        throwsA(isA<DuplicateNameException>()),
      );
    });

    test('更新考试日期与次序', () async {
      final db = DatabaseService.instance;
      await db.init(overridePath: dbPath);
      final first = (await db.loadSnapshot()).exams.first;
      await db.updateExam(
        id: first.id,
        name: '第一次月考（改）',
        date: '2026-09-28',
        seq: 1,
      );
      final updated = (await db.loadSnapshot()).exams.firstWhere(
        (exam) => exam.id == first.id,
      );
      expect(updated.name, '第一次月考（改）');
      expect(updated.date, '2026-09-28');
      expect(updated.seq, 1);
    });

    test('删除考试返回级联删除的成绩条数（432 人 × 8 门 = 3456）', () async {
      final db = DatabaseService.instance;
      await db.init(overridePath: dbPath);
      final last = (await db.loadSnapshot()).exams.last;
      final affected = await db.deleteExam(last.id);
      expect(affected, 3456);
      final after = await db.loadSnapshot();
      expect(after.exams, hasLength(2));
      expect(
        after.scores.values.every((byExam) => !byExam.containsKey(last.id)),
        isTrue,
      );
    });
  });

  group('Provider 课程与考试', () {
    test('新增课程后 Provider 立即刷新课程数与学分统计', () async {
      final provider = await openProvider();
      expect(provider.courses, hasLength(8));
      await provider.addCourse(name: '嵌入式系统设计', credit: 2.5, sortOrder: 9);
      expect(provider.courses, hasLength(9));
      expect(provider.courses.last.name, '嵌入式系统设计');
      expect(provider.courses.last.credit, 2.5);
    });

    test('重复课程名被翻译为中文提示', () async {
      final provider = await openProvider();
      expect(
        () => provider.addCourse(name: '数据结构', credit: 3, sortOrder: 9),
        throwsA(
          isA<AppException>().having((e) => e.message, 'message', '名称已存在'),
        ),
      );
    });

    test('删除当前考试后自动切换到剩余场次中次序最大的一场', () async {
      final provider = await openProvider();
      final current = provider.currentExam!;
      expect(current.name, '期末考试');
      final affected = await provider.deleteExam(current);
      expect(affected, 3456);
      expect(provider.currentExam, isNotNull);
      expect(provider.currentExam!.name, '期中考试');
      expect(provider.exams, hasLength(2));
      // 统计已按新场次重算。
      expect(provider.analyses, isNotEmpty);
    });

    test('删除全部考试后 currentExam 为空，页面进入空态', () async {
      final provider = await openProvider();
      for (final exam in [...provider.sortedExams]) {
        await provider.deleteExam(exam);
      }
      expect(provider.exams, isEmpty);
      expect(provider.currentExam, isNull);
      expect(provider.analyses, isEmpty);
    });

    test('成绩条数与参考人数统计与种子数据一致', () async {
      final provider = await openProvider();
      final dataStructure = provider.courses.firstWhere(
        (course) => course.name == '数据结构',
      );
      expect(provider.scoreCountOfCourse(dataStructure.id), 144);
      expect(provider.studentCountOfCourse(dataStructure.id), 48);
      expect(provider.scoreCountOfExam(provider.currentExam!.id), 384);
    });
  });

  group('批量保存成绩网格', () {
    test('单事务写入、覆盖与清空删除', () async {
      final provider = await openProvider();
      final exam = provider.currentExam!;
      final student = provider.students.first;
      final course = provider.courses.first;
      final cell = (studentId: student.id!, courseId: course.id);

      final written = await provider.saveScoreGrid({cell: 88.5});
      expect(written, 1);
      var snapshot = await DatabaseService.instance.loadSnapshot();
      expect(snapshot.scores[student.id]![exam.id]![course.id], 88.5);

      // 重复保存同一格 = 覆盖（INSERT OR REPLACE），不会产生第二条记录。
      final overwritten = await provider.saveScoreGrid({cell: 91});
      expect(overwritten, 1);
      snapshot = await DatabaseService.instance.loadSnapshot();
      expect(snapshot.scores[student.id]![exam.id]![course.id], 91);
      expect(snapshot.scores[student.id]![exam.id], hasLength(8));

      // 空值 = 不录入 / 删除该条。
      final deleted = await provider.saveScoreGrid({cell: null});
      expect(deleted, 0);
      snapshot = await DatabaseService.instance.loadSnapshot();
      expect(
        snapshot.scores[student.id]![exam.id]!.containsKey(course.id),
        isFalse,
      );
    });

    test('一次保存多个格子且只影响当前考试', () async {
      final provider = await openProvider();
      final exam = provider.currentExam!;
      final otherExam = provider.sortedExams.first;
      final student = provider.students.first;
      final cells = <ScoreCell, double?>{
        (studentId: student.id!, courseId: provider.courses[0].id): 70,
        (studentId: student.id!, courseId: provider.courses[1].id): 80.5,
        (studentId: student.id!, courseId: provider.courses[2].id): null,
      };
      final written = await provider.saveScoreGrid(cells);
      expect(written, 2);
      final snapshot = await DatabaseService.instance.loadSnapshot();
      final current = snapshot.scores[student.id]![exam.id]!;
      expect(current[provider.courses[0].id], 70);
      expect(current[provider.courses[1].id], 80.5);
      expect(current.containsKey(provider.courses[2].id), isFalse);
      // 历史场次不受影响。
      expect(
        snapshot.scores[student.id]![otherExam.id]!.keys,
        containsAll(provider.courses.map((course) => course.id)),
      );
    });

    test('超出 0–100 的成绩被数据库约束拒绝，事务回滚', () async {
      final provider = await openProvider();
      final student = provider.students.first;
      final course = provider.courses.first;
      final before = provider.currentExamScores[student.id]![course.id];
      await expectLater(
        provider.saveScoreGrid({
          (studentId: student.id!, courseId: course.id): 120,
        }),
        throwsA(isA<AppException>()),
      );
      final snapshot = await DatabaseService.instance.loadSnapshot();
      expect(
        snapshot.scores[student.id]![provider.currentExam!.id]![course.id],
        before,
      );
    });

    test('空网格不产生任何写入', () async {
      final provider = await openProvider();
      expect(await provider.saveScoreGrid(const {}), 0);
    });
  });
}
