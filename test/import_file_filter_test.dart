import 'package:flutter_test/flutter_test.dart';
import 'package:student_score_app/services/export_service.dart';

void main() {
  group('isImportableImportFile', () {
    test('接受 csv / xlsx（大小写不敏感）', () {
      expect(ExportService.isImportableImportFile(r'C:\a\新增学生示例.csv'), isTrue);
      expect(ExportService.isImportableImportFile(r'C:\a\Excel批量导入示例.xlsx'), isTrue);
      expect(ExportService.isImportableImportFile(r'C:\a\DATA.CSV'), isTrue);
      expect(ExportService.isImportableImportFile(r'C:\a\SHEET.XLSX'), isTrue);
    });

    test('拒绝非表格文件', () {
      expect(ExportService.isImportableImportFile(r'C:\a\备份_20261211.json'), isFalse);
      expect(ExportService.isImportableImportFile(r'C:\a\说明.txt'), isFalse);
      expect(ExportService.isImportableImportFile(r'C:\a\截图.png'), isFalse);
      expect(ExportService.isImportableImportFile(r'C:\a\成绩单.pdf'), isFalse);
    });

    test('拒绝程序导出的成绩单与备份', () {
      expect(
        ExportService.isImportableImportFile(
          r'C:\a\23人工智能2班_期末考试_考试成绩单_20261211_020548.xlsx',
        ),
        isFalse,
      );
      expect(
        ExportService.isImportableImportFile(r'C:\a\备份_20261211_014845_895.xlsx'),
        isFalse,
      );
    });

    test('演示样例不会被误伤', () {
      // 样例文件名里没有「成绩单」，也没有「备份_」前缀
      expect(
        ExportService.isImportableImportFile(r'C:\a\Excel批量导入示例.xlsx'),
        isTrue,
      );
      expect(
        ExportService.isImportableImportFile(r'C:\a\新增学生示例.csv'),
        isTrue,
      );
    });
  });
}
