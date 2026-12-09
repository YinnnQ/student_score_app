import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:student_score_app/services/xlsx_import_service.dart';
import 'package:student_score_app/services/xlsx_writer.dart';

/// 往返测试：写出的 .xlsx 必须能被本项目的读取器重新解析，
/// 以此验证 ZIP 结构、CRC、XML 转义都合法（Excel 依赖同样的规则）。
void main() {
  test('写入的 xlsx 可以被重新解析，行列与内容一致', () async {
    final rows = <List<String>>[
      <String>['排名', '学号', '姓名', '年龄', '班级', '高等数学(学分4.0)', '平均分'],
      <String>['1', '20230309500208', '吴梓涵', '20', '23人工智能2班', '99.6', '99.94'],
      <String>['2', '20230309500220', '毛明轩', '20', '23人工智能2班', '95.7', '98.17'],
      <String>['3', '20230309500246', '龚欣梦', '19', '23人工智能2班', '95.5', '97.39'],
    ];
    final bytes = XlsxWriter.build(
      rows: rows,
      columnWidths: const <double>[6, 18, 12, 7, 20, 20, 10],
      sheetName: '成绩单',
    );

    final file = File(
      '${Directory.systemTemp.path}${Platform.pathSeparator}xlsx_writer_test.xlsx',
    );
    await file.writeAsBytes(bytes, flush: true);
    addTearDown(() {
      if (file.existsSync()) file.deleteSync();
    });

    final csv = await XlsxImportService.toCsvText(file);
    final lines = csv
        .split(RegExp(r'\r?\n'))
        .where((line) => line.trim().isNotEmpty)
        .toList();

    expect(lines.length, rows.length);
    for (var i = 0; i < rows.length; i++) {
      final cells = lines[i].split(',');
      // 每行前 7 列逐一比对（表头与数据都在其中）
      for (var c = 0; c < 7; c++) {
        expect(cells[c], rows[i][c], reason: '第 ${i + 1} 行第 ${c + 1} 列不一致');
      }
    }
  });
}
