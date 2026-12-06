import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:student_score_app/core/app_info.dart';
import 'package:student_score_app/data/database_service.dart';
import 'package:student_score_app/models/analysis.dart';
import 'package:student_score_app/models/entities.dart';
import 'package:student_score_app/services/analytics_service.dart';
import 'package:student_score_app/services/csv_import_service.dart';
import 'package:student_score_app/services/export_service.dart';

StudentAnalysis _analysis(
  double average, {
  Map<int, double> scores = const {1: 88.0, 2: 90.0},
  String studentNo = 'TEST0001',
  String name = '测试学生',
  String className = '测试班',
  double predicted = 80,
}) {
  return StudentAnalysis(
    student: Student(
      id: 1,
      studentNo: studentNo,
      name: name,
      age: 20,
      className: className,
    ),
    examAverages: const {1: 80},
    currentScores: scores,
    average: average,
    weightedAverage: average,
    grade: AnalyticsService.gradeOf(average, 60),
    passed: average >= 60,
    trend: TrendInfo(
      history: const [78, 80],
      slope: 2,
      r2: 1,
      predicted: predicted,
      label: '稳步上升',
      direction: 1,
    ),
    risk: const RiskInfo(
      score: 0,
      level: 0,
      reasons: [],
      factors: [],
      suggestions: [],
      suggestion: '',
    ),
    weaknesses: const [],
    rank: 1,
    minScore: 80,
    minCourse: '数学',
    failCount: 0,
  );
}

Map<String, Object?> _validBackup() => {
  'app': AppInfo.appName,
  'version': AppInfo.version,
  'students': [
    {
      'id': 1,
      'student_no': 'TEST0001',
      'name': '测试学生',
      'age': 20,
      'class_name': '测试班',
      'created_at': '2026-12-03 10:00:00',
    },
  ],
  'courses': [
    {'id': 1, 'name': '数学', 'credit': 3.0, 'sort_order': 0},
  ],
  'exams': [
    {'id': 1, 'name': '期末考试', 'exam_date': '2026-12-03', 'seq': 1},
  ],
  'scores': [
    {'studentId': 1, 'courseId': 1, 'examId': 1, 'score': 88},
  ],
};

void main() {
  group('统计口径回归', () {
    test('班级分数段在 60、65、70 及格线下都与当前规则一致', () {
      const averages = [59.0, 65.0, 75.0];
      final analyses = [for (final value in averages) _analysis(value)];
      for (final line in [60.0, 65.0, 70.0]) {
        final stats = AnalyticsService.classStats(analyses, line);
        expect(
          stats.distribution,
          AnalyticsService.distribution(averages, passingLine: line),
        );
        expect(
          stats.passCount,
          averages.where((value) => value >= line).length,
        );
      }
    });

    test('部分成绩的不及格占比只以已录课程为分母', () {
      const student = Student(
        id: 1,
        studentNo: 'TEST0001',
        name: '测试学生',
        age: 20,
        className: '测试班',
      );
      const courses = [
        Course(id: 1, name: '数学', credit: 4),
        Course(id: 2, name: '英语', credit: 3),
        Course(id: 3, name: '程序设计', credit: 2),
      ];
      const exam = Exam(id: 1, name: '期末', date: '2026-12-03', seq: 1);
      final result = AnalyticsService.analyze(
        students: const [student],
        courses: courses,
        exams: const [exam],
        scores: const {
          1: {
            1: {1: 50.0, 2: 80.0},
          },
        },
        passingLine: 60,
      );
      expect(result.single.currentScores, hasLength(2));
      expect(result.single.failCount, 1);
      expect(result.single.risk.factors[2].detail, contains('1/2 门课程'));
      expect(result.single.risk.factors[2].detail, isNot(contains('1/3')));
    });
  });

  group('CSV 空值与公式安全', () {
    const courses = [
      Course(id: 1, name: '数学', credit: 4),
      Course(id: 2, name: '英语', credit: 3),
    ];
    const exam = Exam(id: 1, name: '期末', date: '2026-12-03', seq: 1);

    test('空成绩可导入且真实 0 分不会被当成空值', () {
      final result = CsvImportService.parse(
        '学号,姓名,年龄,班级,数学,英语\nTEST0001,测试学生,20,测试班,0,',
        courses,
      );
      expect(result.errors, isEmpty);
      expect(result.rows.single.scores, {1: 0.0});
    });

    test('全空成绩不会生成无法管理的空档案', () {
      final result = CsvImportService.parse(
        '学号,姓名,年龄,班级,数学,英语\nTEST0001,测试学生,20,测试班,,',
        courses,
      );
      expect(result.rows, isEmpty);
      expect(result.errors.single.line, 2);
      expect(result.errors.single.message, contains('请至少录入一门'));
    });

    test('带引号文件以单独 CR 结束时报告格式错误而不越界', () {
      final result = CsvImportService.parse(
        '学号,姓名,年龄,班级,数学\nTEST0001,"测试学生\r',
        courses,
      );
      expect(result.rows, isEmpty);
      expect(result.errors.single.message, contains('未闭合'));
    });

    test('NaN 与无穷大不作为合法成绩导入', () {
      final result = CsvImportService.parse(
        '学号,姓名,年龄,班级,数学\nTEST0001,测试学生,20,测试班,NaN',
        courses,
      );
      expect(result.rows, isEmpty);
      expect(result.errors.single.message, contains('不是 0～100'));
    });

    test('带换行与逗号的引号字段可以正确导入', () {
      final result = CsvImportService.parse(
        '学号,姓名,年龄,班级,数学,英语\nTEST0001,"张\n三",20,"一班,实验组",80,',
        courses,
      );
      expect(result.errors, isEmpty);
      expect(result.rows.single.name, '张\n三');
      expect(result.rows.single.className, '一班,实验组');
      expect(result.rows.single.scores, {1: 80.0});
    });

    test('未闭合引号给出明确错误而不是拆成错误数据', () {
      final result = CsvImportService.parse(
        '学号,姓名,年龄,班级,数学\nTEST0001,"张三,20,测试班,80',
        courses,
      );
      expect(result.rows, isEmpty);
      expect(result.errors.single.message, contains('未闭合'));
    });

    test('CSV 未录成绩为空，真实 0 分仍为数字', () {
      final csv = ExportService.buildCsv(
        analyses: [
          _analysis(0, scores: const {1: 0.0}),
        ],
        courses: courses,
        exams: const [exam],
      );
      expect(csv, contains('测试班,0.0,,0.00'));
      final parsed = CsvImportService.parse(csv, courses);
      expect(parsed.errors, isEmpty);
      expect(parsed.rows.single.scores, {1: 0.0});
    });

    test('文本公式被转义，数字预测值仍为数字', () {
      final csv = ExportService.buildCsv(
        analyses: [
          _analysis(
            80,
            studentNo: '-2+3',
            name: '+1+1',
            className: '@SUM(1,2)',
            predicted: -3.5,
          ),
        ],
        courses: const [Course(id: 1, name: '=数学', credit: 4)],
        exams: const [exam],
      );
      expect(csv, contains("'=数学"));
      // 含逗号的班级字段按 RFC 4180 加双引号，公式防护仍位于字段开头。
      expect(csv, contains(",'-2+3,'+1+1,20,\"'@SUM(1,2)\""));
      expect(csv, contains(',-3.50'));
      expect(csv, isNot(contains(",'-3.50")));
    });

    test('公式防护字段导出再导入不会残留保护符号', () {
      const guardedCourses = [Course(id: 1, name: '=数学', credit: 4)];
      final csv = ExportService.buildCsv(
        analyses: [
          _analysis(
            88,
            scores: const {1: 88},
            name: '+测试学生',
            className: '-测试班',
          ),
        ],
        courses: guardedCourses,
        exams: const [exam],
      );
      final parsed = CsvImportService.parse(csv, guardedCourses);
      expect(parsed.errors, isEmpty);
      expect(parsed.rows.single.name, '+测试学生');
      expect(parsed.rows.single.className, '-测试班');
      expect(parsed.rows.single.scores, {1: 88.0});
    });
  });

  group('JSON 恢复事务安全', () {
    late Directory tempDir;
    late DatabaseService database;

    setUpAll(() {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    });

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('backup_safety_');
      database = DatabaseService.instance;
      await database.close();
      await database.init(overridePath: p.join(tempDir.path, 'test.db'));
    });

    tearDown(() async {
      await database.close();
      if (await tempDir.exists()) await tempDir.delete(recursive: true);
    });

    test('合法备份恢复完整四表和成绩', () async {
      await database.importJson(jsonEncode(_validBackup()));
      final snapshot = await database.loadSnapshot();
      expect(snapshot.students.single.name, '测试学生');
      expect(snapshot.courses.single.credit, 3);
      expect(snapshot.exams.single.name, '期末考试');
      expect(snapshot.scores[1]?[1]?[1], 88);
    });

    test('本系统合法空备份也可恢复，不被误判为损坏', () async {
      final backup = _validBackup()
        ..['students'] = <Object?>[]
        ..['courses'] = <Object?>[]
        ..['exams'] = <Object?>[]
        ..['scores'] = <Object?>[];
      await database.importJson(jsonEncode(backup));
      final snapshot = await database.loadSnapshot();
      expect(snapshot.students, isEmpty);
      expect(snapshot.courses, isEmpty);
      expect(snapshot.exams, isEmpty);
      expect(snapshot.scores, isEmpty);
    });

    test('越界成绩在覆盖前被拒绝且原数据完全保留', () async {
      final before = await database.loadSnapshot();
      final invalid = _validBackup();
      (invalid['scores'] as List).first['score'] = 120;
      await expectLater(
        database.importJson(jsonEncode(invalid)),
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'message',
            contains('原数据未修改'),
          ),
        ),
      );
      final after = await database.loadSnapshot();
      expect(after.students.length, before.students.length);
      expect(after.courses.length, before.courses.length);
      expect(after.exams.length, before.exams.length);
      expect(after.scores, before.scores);
    });

    test('重复 ID、孤立引用和字段类型错误均不会清空原数据', () async {
      final beforeCount = (await database.loadSnapshot()).students.length;
      final duplicates = _validBackup();
      (duplicates['students'] as List).add({
        'id': 1,
        'student_no': 'TEST0002',
        'name': '重复编号',
        'age': 21,
        'class_name': '测试班',
        'created_at': '',
      });
      final orphan = _validBackup();
      (orphan['scores'] as List).first['courseId'] = 999;
      final wrongType = _validBackup();
      (wrongType['students'] as List).first['age'] = '20';

      for (final backup in [duplicates, orphan, wrongType]) {
        await expectLater(
          database.importJson(jsonEncode(backup)),
          throwsA(isA<FormatException>()),
        );
        expect((await database.loadSnapshot()).students.length, beforeCount);
      }
    });

    test('非本系统文件与不完整结构均有明确格式错误', () async {
      for (final content in [
        'not json',
        '[]',
        '{"students":[],"courses":[],"exams":[]}',
        jsonEncode({'app': '其他应用', 'version': '1.0'}),
      ]) {
        await expectLater(
          database.importJson(content),
          throwsA(isA<FormatException>()),
        );
      }
      expect((await database.loadSnapshot()).students, hasLength(432));
    });
  });
}
