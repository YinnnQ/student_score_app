import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:student_score_app/data/database_service.dart';
import 'package:student_score_app/models/entities.dart';

void main() {
  late Directory tempDir;
  late String dbPath;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('score_db_test_');
    dbPath = p.join(tempDir.path, 'test.db');
    await DatabaseService.instance.close();
  });

  tearDown(() async {
    await DatabaseService.instance.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('首次打开数据库自动建表并写入演示数据', () async {
    final db = DatabaseService.instance;
    await db.init(overridePath: dbPath);
    final snapshot = await db.loadSnapshot();
    expect(snapshot.students, hasLength(432));
    expect(snapshot.courses, hasLength(8));
    expect(snapshot.exams, hasLength(3));
    var total = 0;
    for (final student in snapshot.scores.values) {
      for (final exam in student.values) {
        total += exam.length;
      }
    }
    expect(total, 10368);
    expect(await File(dbPath).exists(), isTrue);
  });

  test('新增、编辑、删除学生并保持成绩同步', () async {
    final db = DatabaseService.instance;
    await db.init(overridePath: dbPath);
    final snapshot = await db.loadSnapshot();
    final courseIds = snapshot.courses.map((c) => c.id).toList();
    final examId = snapshot.exams.last.id;

    final id = await db.insertStudent(
      student: const Student(
        studentNo: 'TEST0001',
        name: '测试学生',
        age: 20,
        className: '测试班',
        createdAt: '2026-12-01 10:00:00',
      ),
      scores: {for (final cid in courseIds) cid: 80.0},
      examId: examId,
    );

    var current = await db.loadSnapshot();
    expect(current.students, hasLength(433));
    expect(current.scores[id]![examId]!.length, 8);

    await db.updateStudent(
      student: Student(
        id: id,
        studentNo: 'TEST0001',
        name: '测试学生改',
        age: 21,
        className: '测试班',
        createdAt: '2026-12-01 10:00:00',
      ),
      scores: {for (final cid in courseIds) cid: 95.0},
      examId: examId,
    );
    current = await db.loadSnapshot();
    final updated = current.students.firstWhere((s) => s.id == id);
    expect(updated.name, '测试学生改');
    expect(updated.age, 21);
    expect(current.scores[id]![examId]![courseIds.first], 95.0);

    // 外键级联删除成绩
    await db.deleteStudent(id);
    current = await db.loadSnapshot();
    expect(current.students.where((s) => s.id == id), isEmpty);
    expect(current.scores.containsKey(id), isFalse);
  });

  test('重复学号被唯一约束拦截', () async {
    final db = DatabaseService.instance;
    await db.init(overridePath: dbPath);
    final snapshot = await db.loadSnapshot();
    final examId = snapshot.exams.last.id;
    final existing = snapshot.students.first;
    await expectLater(
      db.insertStudent(
        student: Student(
          studentNo: existing.studentNo,
          name: '重复学号',
          age: 20,
          className: '测试班',
          createdAt: '2026-12-01 10:00:00',
        ),
        scores: {for (final c in snapshot.courses) c.id: 60.0},
        examId: examId,
      ),
      throwsA(anything),
    );
  });

  test('JSON 备份与恢复可以完整还原数据', () async {
    final db = DatabaseService.instance;
    await db.init(overridePath: dbPath);
    final json = await db.exportJson();
    expect(json.contains('"students"'), isTrue);

    await db.clearAll();
    expect((await db.loadSnapshot()).students, isEmpty);

    await db.importJson(json);
    final restored = await db.loadSnapshot();
    expect(restored.students, hasLength(432));
    expect(restored.courses, hasLength(8));
  });

  test('重置演示数据恢复初始状态', () async {
    final db = DatabaseService.instance;
    await db.init(overridePath: dbPath);
    await db.clearAll();
    expect((await db.loadSnapshot()).students, isEmpty);
    await db.resetDemoData();
    expect((await db.loadSnapshot()).students, hasLength(432));
  });

  test('旧版本数据库升级时迁移历史成绩', () async {
    // 构造 version=1 的旧数据库（students 表用 JSON 保存成绩）
    final legacy = await databaseFactory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE students(
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              name TEXT NOT NULL,
              age INTEGER NOT NULL,
              studentId TEXT UNIQUE NOT NULL,
              scores TEXT NOT NULL
            )
          ''');
          await db.insert('students', {
            'name': '历史学生',
            'age': 20,
            'studentId': '20230001',
            'scores': '[80.0,90.0]',
          });
        },
      ),
    );
    await legacy.close();

    final db = DatabaseService.instance;
    await db.init(overridePath: dbPath);
    final snapshot = await db.loadSnapshot();
    expect(snapshot.students, hasLength(1));
    expect(snapshot.students.first.name, '历史学生');
    expect(snapshot.courses.first.name, '历史综合成绩');
    final migrated = snapshot.scores[snapshot.students.first.id];
    expect(migrated, isNotNull);
    expect(migrated!.values.first.values.first, closeTo(85.0, 1e-9));
  });

  test('学号存在性检查支持排除自身', () async {
    final db = DatabaseService.instance;
    await db.init(overridePath: dbPath);
    final snapshot = await db.loadSnapshot();
    final existing = snapshot.students.first;
    expect(await db.studentNoExists(existing.studentNo), isTrue);
    expect(
      await db.studentNoExists(existing.studentNo, excludeId: existing.id),
      isFalse,
    );
    expect(await db.studentNoExists(existing.studentNo, excludeId: -1), isTrue);
  });

  test('upsertScores 只更新指定课程的成绩', () async {
    final db = DatabaseService.instance;
    await db.init(overridePath: dbPath);
    final snapshot = await db.loadSnapshot();
    final courseIds = snapshot.courses.map((c) => c.id).toList();
    final examId = snapshot.exams.last.id;
    final id = await db.insertStudent(
      student: const Student(
        studentNo: 'UPSERT01',
        name: '增量测试',
        age: 20,
        className: '测试班',
        createdAt: '2026-12-01 10:00:00',
      ),
      scores: {for (final cid in courseIds) cid: 80.0},
      examId: examId,
    );
    await db.upsertScores(
      studentId: id,
      scores: {courseIds.first: 99.0},
      examId: examId,
    );
    final current = await db.loadSnapshot();
    expect(current.scores[id]![examId]![courseIds.first], 99.0);
    expect(current.scores[id]![examId]![courseIds[1]], 80.0);
  });

  test('编辑学生只覆盖当前考试，历史场次成绩保留', () async {
    final db = DatabaseService.instance;
    await db.init(overridePath: dbPath);
    final snapshot = await db.loadSnapshot();
    final courseIds = snapshot.courses.map((c) => c.id).toList();
    final exam1 = snapshot.exams.first.id;
    final exam2 = snapshot.exams[1].id;
    final id = await db.insertStudent(
      student: const Student(
        studentNo: 'HIST0001',
        name: '历史测试',
        age: 20,
        className: '测试班',
        createdAt: '2026-12-01 10:00:00',
      ),
      scores: {for (final cid in courseIds) cid: 70.0},
      examId: exam1,
    );
    await db.updateStudent(
      student: Student(
        id: id,
        studentNo: 'HIST0001',
        name: '历史测试',
        age: 20,
        className: '测试班',
        createdAt: '2026-12-01 10:00:00',
      ),
      scores: {for (final cid in courseIds) cid: 90.0},
      examId: exam2,
    );
    final current = await db.loadSnapshot();
    expect(current.scores[id]![exam1]![courseIds.first], 70.0);
    expect(current.scores[id]![exam2]![courseIds.first], 90.0);
  });

  test('导入缺少必要数据表的 JSON 会抛出格式异常', () async {
    final db = DatabaseService.instance;
    await db.init(overridePath: dbPath);
    await expectLater(
      db.importJson('{"students":[],"courses":[],"exams":[]}'),
      throwsA(isA<FormatException>()),
    );
    await expectLater(db.importJson('not a json'), throwsA(anything));
  });

  test('备份恢复后课程学分保持不变', () async {
    final db = DatabaseService.instance;
    await db.init(overridePath: dbPath);
    final before = await db.loadSnapshot();
    final json = await db.exportJson();
    await db.clearAll();
    await db.importJson(json);
    final after = await db.loadSnapshot();
    expect(after.courses.length, before.courses.length);
    for (var i = 0; i < before.courses.length; i++) {
      expect(after.courses[i].credit, before.courses[i].credit);
      expect(after.courses[i].name, before.courses[i].name);
    }
  });

  test('清空学生数据时保留课程与考试场次', () async {
    final db = DatabaseService.instance;
    await db.init(overridePath: dbPath);
    await db.clearAll();
    final snapshot = await db.loadSnapshot();
    expect(snapshot.students, isEmpty);
    expect(snapshot.courses, hasLength(8));
    expect(snapshot.exams, hasLength(3));
  });

  test('重置演示数据可以重复执行', () async {
    final db = DatabaseService.instance;
    await db.init(overridePath: dbPath);
    await db.resetDemoData();
    await db.resetDemoData();
    final snapshot = await db.loadSnapshot();
    expect(snapshot.students, hasLength(432));
    expect(snapshot.courses, hasLength(8));
  });

  test('importRows 批量新增学生与成绩', () async {
    final db = DatabaseService.instance;
    await db.init(overridePath: dbPath);
    final snapshot = await db.loadSnapshot();
    final courseIds = snapshot.courses.map((c) => c.id).toList();
    final examId = snapshot.exams.last.id;
    final result = await db.importRows(
      rows: [
        (
          studentNo: 'IMP0001',
          name: '导入甲',
          age: 19,
          className: '测试班',
          scores: {for (final id in courseIds) id: 80.0},
        ),
        (
          studentNo: 'IMP0002',
          name: '导入乙',
          age: 21,
          className: '测试班',
          scores: {for (final id in courseIds) id: 90.0},
        ),
      ],
      examId: examId,
      overwrite: false,
    );
    expect(result.inserted, 2);
    expect(result.updated, 0);
    expect(result.skipped, 0);
    final current = await db.loadSnapshot();
    expect(current.students, hasLength(434));
    final imported = current.students.firstWhere(
      (s) => s.studentNo == 'IMP0001',
    );
    expect(current.scores[imported.id]![examId]!.length, courseIds.length);
  });

  test('importRows 在 overwrite=false 时跳过已存在学号', () async {
    final db = DatabaseService.instance;
    await db.init(overridePath: dbPath);
    final snapshot = await db.loadSnapshot();
    final existing = snapshot.students.first;
    final courseIds = snapshot.courses.map((c) => c.id).toList();
    final examId = snapshot.exams.last.id;
    final result = await db.importRows(
      rows: [
        (
          studentNo: existing.studentNo,
          name: '不应覆盖',
          age: 20,
          className: '测试班',
          scores: {for (final id in courseIds) id: 60.0},
        ),
      ],
      examId: examId,
      overwrite: false,
    );
    expect(result.skipped, 1);
    expect(result.inserted, 0);
    final current = await db.loadSnapshot();
    expect(
      current.students.firstWhere((s) => s.id == existing.id).name,
      existing.name,
    );
  });

  test('importRows 在 overwrite=true 时覆盖基本信息与本次成绩且保留历史场次', () async {
    final db = DatabaseService.instance;
    await db.init(overridePath: dbPath);
    final snapshot = await db.loadSnapshot();
    final courseIds = snapshot.courses.map((c) => c.id).toList();
    final exam1 = snapshot.exams.first.id;
    final exam3 = snapshot.exams.last.id;
    final id = await db.insertStudent(
      student: const Student(
        studentNo: 'OVR0001',
        name: '覆盖前',
        age: 20,
        className: '测试班',
        createdAt: '2026-12-01 10:00:00',
      ),
      scores: {for (final cid in courseIds) cid: 70.0},
      examId: exam1,
    );
    final result = await db.importRows(
      rows: [
        (
          studentNo: 'OVR0001',
          name: '覆盖后',
          age: 22,
          className: '新班级',
          scores: {for (final cid in courseIds) cid: 99.0},
        ),
      ],
      examId: exam3,
      overwrite: true,
    );
    expect(result.updated, 1);
    final current = await db.loadSnapshot();
    final updated = current.students.firstWhere((s) => s.id == id);
    expect(updated.name, '覆盖后');
    expect(updated.age, 22);
    expect(updated.className, '新班级');
    expect(current.scores[id]![exam1]![courseIds.first], 70.0);
    expect(current.scores[id]![exam3]![courseIds.first], 99.0);
  });
}
