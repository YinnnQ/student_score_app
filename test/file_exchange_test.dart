import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:student_score_app/data/database_service.dart';
import 'package:student_score_app/providers/student_provider.dart';
import 'package:student_score_app/services/export_service.dart';
import 'package:student_score_app/services/file_exchange_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory dir;
  late StudentProvider provider;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    dir = Directory(
      p.join(
        'test_tmp',
        'file_exchange_${DateTime.now().microsecondsSinceEpoch}',
      ),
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
    ExportService.overrideDirectory(null);
    await DatabaseService.instance.close();
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  test('从指定 JSON 文件恢复全部学生与成绩', () async {
    final path = p.join(dir.path, 'selected_backup.json');
    await File(
      path,
    ).writeAsString(await DatabaseService.instance.exportJson(), flush: true);

    await provider.deleteStudent(provider.analyses.first);
    expect(provider.analyses.length, 47);

    final restored = await provider.restoreBackupFromPath(path);
    expect(restored, path);
    expect(provider.analyses.length, 48);
  });

  test('指定备份文件不存在时给出明确业务异常', () async {
    await expectLater(
      provider.restoreBackupFromPath(p.join(dir.path, 'missing.json')),
      throwsA(isA<AppException>()),
    );
  });

  test('桌面端不调用移动分享通道，直接返回 false', () async {
    // 测试进程运行在 Windows，canShare 应为 false；这里也验证它不会去
    // 访问文件或触发平台通道。
    expect(FileExchangeService.canShare, isFalse);
    final shared = await FileExchangeService.shareFile(
      p.join(dir.path, 'not-needed.csv'),
    );
    expect(shared, isFalse);
  });

  test('真实数据库完整执行备份、清空和恢复，全部历史成绩不丢失', () async {
    final directory = p.join(dir.path, 'export');
    ExportService.overrideDirectory(directory);
    final before = await DatabaseService.instance.loadSnapshot();
    final path = await provider.createBackup();
    final originalContent = await File(path).readAsString();

    await provider.clearAllData();
    expect(provider.students, isEmpty);
    final restoredPath = await provider.restoreBackupFromPath(path);
    final after = await DatabaseService.instance.loadSnapshot();

    expect(restoredPath, path);
    expect(provider.students, hasLength(48));
    expect(
      after.students.map((student) => student.toMap()).toList(),
      before.students.map((student) => student.toMap()).toList(),
    );
    expect(
      after.courses.map((course) => course.toMap()).toList(),
      before.courses.map((course) => course.toMap()).toList(),
    );
    expect(
      after.exams.map((exam) => exam.toMap()).toList(),
      before.exams.map((exam) => exam.toMap()).toList(),
    );
    expect(after.scores, before.scores);
    expect(await File(path).readAsString(), originalContent);
    final secondPath = await provider.createBackup();
    expect(secondPath, isNot(path));
    expect(await provider.latestBackupPath(), secondPath);
    expect(originalContent, contains('"formatVersion": 1'));
    expect(await File(path).exists(), isTrue);
    expect(await File(secondPath).exists(), isTrue);
  });
}
