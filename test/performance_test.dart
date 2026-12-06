import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:student_score_app/data/database_service.dart';
import 'package:student_score_app/services/analytics_service.dart';
import 'package:student_score_app/models/entities.dart';

/// 性能基准测试：测量数据库快照读取与全量分析的耗时。
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test('数据库快照与分析耗时基准', () async {
    final dir = Directory(
      p.join('test_tmp', 'perf_${DateTime.now().microsecondsSinceEpoch}'),
    );
    await dir.create(recursive: true);
    final db = DatabaseService.instance;
    await db.close();
    await db.init(overridePath: p.join(dir.path, 'perf.db'));
    final snapshot = await db.loadSnapshot();

    // 预热
    for (var i = 0; i < 3; i++) {
      await db.loadSnapshot();
      AnalyticsService.analyze(
        students: snapshot.students,
        courses: snapshot.courses,
        exams: snapshot.exams,
        scores: snapshot.scores,
        passingLine: 60,
      );
    }

    final loadWatch = Stopwatch()..start();
    for (var i = 0; i < 20; i++) {
      await db.loadSnapshot();
    }
    loadWatch.stop();

    final analyses = AnalyticsService.analyze(
      students: snapshot.students,
      courses: snapshot.courses,
      exams: snapshot.exams,
      scores: snapshot.scores,
      passingLine: 60,
    );
    final analyzeWatch = Stopwatch()..start();
    for (var i = 0; i < 200; i++) {
      AnalyticsService.analyze(
        students: snapshot.students,
        courses: snapshot.courses,
        exams: snapshot.exams,
        scores: snapshot.scores,
        passingLine: 60,
      );
    }
    analyzeWatch.stop();

    final statsWatch = Stopwatch()..start();
    for (var i = 0; i < 1000; i++) {
      AnalyticsService.classStats(analyses, 60);
      AnalyticsService.courseStats(analyses, snapshot.courses, 60);
    }
    statsWatch.stop();

    // 千条规模：把成绩矩阵复制放大到 12 名学生 × 3 次考试 × 5 门课
    final bigStudents = <Student>[];
    final bigScores = <int, Map<int, Map<int, double>>>{};
    final courses = snapshot.courses;
    final exams = snapshot.exams;
    for (var i = 0; i < 1000; i++) {
      final sid = 100000 + i;
      bigStudents.add(
        Student(
          id: sid,
          studentNo: 'S${sid.toString().padLeft(6, '0')}',
          name: '学生$i',
          age: 20,
          className: '压力测试班',
        ),
      );
      bigScores[sid] = {
        for (final exam in exams)
          exam.id: {
            for (final course in courses)
              course.id: 60.0 + (i + exam.id + course.id) % 40,
          },
      };
    }
    final perf1000 = Stopwatch()..start();
    AnalyticsService.analyze(
      students: bigStudents,
      courses: courses,
      exams: exams,
      scores: bigScores,
      passingLine: 60,
    );
    perf1000.stop();

    final loadMs = loadWatch.elapsedMicroseconds / 20 / 1000;
    final analyzeMs = analyzeWatch.elapsedMicroseconds / 200 / 1000;
    final statsMs = statsWatch.elapsedMicroseconds / 1000 / 1000;
    // ignore: avoid_print
    print('PERF load_snapshot_ms=${loadMs.toStringAsFixed(2)}');
    // ignore: avoid_print
    print('PERF analyze_12_ms=${analyzeMs.toStringAsFixed(3)}');
    // ignore: avoid_print
    print('PERF stats_1000x_ms=${statsMs.toStringAsFixed(3)}');
    // ignore: avoid_print
    print(
      'PERF analyze_1000_students_ms=${perf1000.elapsedMicroseconds / 1000.0}',
    );

    expect(loadMs, lessThan(200));
    expect(analyzeMs, lessThan(20));

    await db.close();
    await dir.delete(recursive: true);
  });
}
