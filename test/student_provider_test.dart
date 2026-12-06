import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:student_score_app/data/database_service.dart';
import 'package:student_score_app/models/entities.dart';
import 'package:student_score_app/providers/student_provider.dart';

/// 业务状态层回归测试：重点覆盖切换考试后撤销删除（B4）与撤销有效性。
void main() {
  late Directory dir;
  late StudentProvider provider;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    dir = Directory(
      p.join('test_tmp', 'provider_${DateTime.now().microsecondsSinceEpoch}'),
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

  test('B4 撤销删除完整恢复所有历史考试，而不是只恢复当前考试', () async {
    final firstExam = provider.sortedExams.first;
    final lastExam = provider.sortedExams.last;
    provider.selectExam(firstExam.id);
    final target = provider.analyses.first;
    final courseId = provider.courses.first.id;
    final originalScore = target.currentScores[courseId]!;
    final originalHistory = (await DatabaseService.instance.loadSnapshot())
        .scores[target.student.id]!;

    await provider.deleteStudent(target);
    expect(provider.hasUndo, isTrue);
    expect(provider.undoExamName, firstExam.name);

    // 删除后切换到另一场考试，再点撤销：每场考试、每门课程都须原样恢复。
    provider.selectExam(lastExam.id);
    expect(provider.hasUndo, isTrue);
    await provider.undoDelete();

    final snapshot = await DatabaseService.instance.loadSnapshot();
    final restored = snapshot.students.firstWhere(
      (s) => s.studentNo == target.student.studentNo,
    );
    expect(snapshot.scores[restored.id], originalHistory);
    expect(snapshot.scores[restored.id]!.containsKey(firstExam.id), isTrue);
    expect(snapshot.scores[restored.id]!.containsKey(lastExam.id), isTrue);
    expect(
      snapshot.scores[restored.id]![firstExam.id]![courseId],
      originalScore,
    );
    expect(provider.hasUndo, isFalse);
  });

  test('撤销记录在学号被重新占用后自动失效', () async {
    provider.selectExam(provider.sortedExams.first.id);
    final target = provider.analyses.first;
    final examId = provider.currentExam!.id;
    await provider.deleteStudent(target);

    // 模拟另一位操作者用同一学号重新录入。
    await DatabaseService.instance.insertStudent(
      student: Student(
        studentNo: target.student.studentNo,
        name: target.student.name,
        age: target.student.age,
        className: target.student.className,
        createdAt: target.student.createdAt,
      ),
      scores: {provider.courses.first.id: 60},
      examId: examId,
    );
    await provider.refresh();

    expect(provider.hasUndo, isFalse);
    expect(provider.undoDelete(), throwsA(isA<AppException>()));
  });

  test('原考试被删除后撤销失效，不残留无归属成绩', () async {
    final target = provider.analyses.first;
    final originalExam = provider.currentExam!;
    await provider.deleteStudent(target);
    await provider.deleteExam(originalExam);

    expect(provider.hasUndo, isFalse);
    await expectLater(provider.undoDelete(), throwsA(isA<AppException>()));
    final snapshot = await DatabaseService.instance.loadSnapshot();
    expect(
      snapshot.students.any((s) => s.studentNo == target.student.studentNo),
      isFalse,
    );
    expect(snapshot.exams.any((exam) => exam.id == originalExam.id), isFalse);
  });

  test('相关课程被删除后撤销失效，不残留无归属成绩', () async {
    final target = provider.analyses.first;
    final originalCourse = provider.courses.first;
    await provider.deleteStudent(target);
    await provider.deleteCourse(originalCourse);

    expect(provider.hasUndo, isFalse);
    await expectLater(provider.undoDelete(), throwsA(isA<AppException>()));
    final snapshot = await DatabaseService.instance.loadSnapshot();
    expect(
      snapshot.students.any((s) => s.studentNo == target.student.studentNo),
      isFalse,
    );
    expect(
      snapshot.courses.any((course) => course.id == originalCourse.id),
      isFalse,
    );
  });
}
