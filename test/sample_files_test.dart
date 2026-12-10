import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:student_score_app/services/export_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ensureSampleFiles', () {
    test('把内置示例释放到目录，且内容非空', () async {
      final dir = await ExportService.ensureSampleFiles(overwrite: true);

      for (final name in ExportService.sampleFileNames) {
        final file = File('${dir.path}${Platform.pathSeparator}$name');
        expect(await file.exists(), isTrue, reason: '$name 未生成');
        expect(await file.length(), greaterThan(0), reason: '$name 为空');
      }
    });

    test('已存在时不覆盖（除非 overwrite）', () async {
      final dir = await ExportService.ensureSampleFiles(overwrite: true);
      final csv = File(
        '${dir.path}${Platform.pathSeparator}新增学生示例.csv',
      );
      await csv.writeAsString('标记', flush: true);

      await ExportService.ensureSampleFiles();
      expect(await csv.readAsString(), '标记', reason: '不应覆盖已有文件');

      await ExportService.ensureSampleFiles(overwrite: true);
      expect(await csv.readAsString(), isNot('标记'), reason: 'overwrite 应重新写入');
    });
  });
}
