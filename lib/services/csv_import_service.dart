import '../models/entities.dart';

/// CSV 成绩单解析服务。
///
/// 支持本系统导出的成绩单格式（含 BOM、引号转义、课程学分后缀），
/// 也兼容手工整理的同名列格式。解析与校验全部为纯函数，可单元测试。
class CsvImportService {
  CsvImportService._();

  static const List<String> requiredHeaders = ['学号', '姓名', '年龄', '班级'];

  /// 解析结果：有效行、错误行与总行数。
  static CsvParseResult parse(String content, List<Course> courses) {
    final errors = <CsvRowError>[];
    final rows = <CsvStudentRow>[];
    if (content.trim().isEmpty) {
      return CsvParseResult(
        rows: const [],
        errors: [const CsvRowError(line: 0, message: '文件内容为空')],
        total: 0,
      );
    }
    var text = content;
    if (text.startsWith('\uFEFF')) text = text.substring(1);
    final List<({List<String> cells, int line})> records;
    try {
      records = _records(text);
    } on FormatException catch (error) {
      return CsvParseResult(
        rows: const [],
        errors: [CsvRowError(line: 0, message: error.message)],
        total: 0,
      );
    }
    if (records.isEmpty) {
      return CsvParseResult(
        rows: const [],
        errors: [const CsvRowError(line: 1, message: '缺少表头')],
        total: 0,
      );
    }
    final headers = records.first.cells
        .map((cell) => _restoreSpreadsheetText(cell.trim()))
        .toList();

    int indexOf(String name) => headers.indexWhere((h) => h == name);
    final sidIndex = indexOf('学号');
    final nameIndex = indexOf('姓名');
    final ageIndex = indexOf('年龄');
    final classIndex = indexOf('班级');
    final missing = <String>[];
    if (sidIndex < 0) missing.add('学号');
    if (nameIndex < 0) missing.add('姓名');
    if (ageIndex < 0) missing.add('年龄');
    if (classIndex < 0) missing.add('班级');
    if (missing.isNotEmpty) {
      return CsvParseResult(
        rows: const [],
        errors: [CsvRowError(line: 1, message: '表头缺少列：${missing.join('、')}')],
        total: 0,
      );
    }

    // 课程列：表头形如“高等数学(学分4.0)”，按课程名前缀匹配。
    final courseColumns = <int, Course>{};
    for (var i = 0; i < headers.length; i++) {
      final header = headers[i];
      for (final course in courses) {
        if (header == course.name || header.startsWith('${course.name}(')) {
          courseColumns[i] = course;
          break;
        }
      }
    }
    if (courseColumns.isEmpty) {
      return CsvParseResult(
        rows: const [],
        errors: [const CsvRowError(line: 1, message: '表头中未找到任何课程列')],
        total: 0,
      );
    }

    final seen = <String>{};
    var total = 0;
    for (final record in records.skip(1)) {
      final line = record.line;
      final cells = record.cells;
      if (cells.every((cell) => cell.trim().isEmpty)) continue;
      final first = cells.isEmpty ? '' : cells.first.trim();
      // 跳过导出文件末尾的说明行（导出时间/考试场次/统计口径）。
      if (first.startsWith('导出时间') ||
          first.startsWith('考试场次') ||
          first.startsWith('统计口径')) {
        continue;
      }
      total++;

      String cell(int index) => index < cells.length ? cells[index].trim() : '';
      String textCell(int index) => _restoreSpreadsheetText(cell(index));
      final studentNo = textCell(sidIndex);
      final name = textCell(nameIndex);
      final ageText = cell(ageIndex);
      final className = textCell(classIndex);

      if (studentNo.isEmpty) {
        errors.add(CsvRowError(line: line, message: '学号为空'));
        continue;
      }
      if (name.isEmpty) {
        errors.add(CsvRowError(line: line, message: '姓名为空'));
        continue;
      }
      final age = int.tryParse(ageText);
      if (age == null || age < 15 || age > 60) {
        errors.add(CsvRowError(line: line, message: '年龄“$ageText”不在 15～60 之间'));
        continue;
      }
      if (seen.contains(studentNo)) {
        errors.add(CsvRowError(line: line, message: '学号 $studentNo 在文件中重复'));
        continue;
      }

      final scores = <int, double>{};
      var bad = false;
      for (final entry in courseColumns.entries) {
        final valueText = cell(entry.key);
        // 空单元格代表该课程尚未录入，既不是 0 分，也不应让整行失败。
        if (valueText.isEmpty) continue;
        final value = double.tryParse(valueText);
        if (value == null || !value.isFinite || value < 0 || value > 100) {
          errors.add(
            CsvRowError(
              line: line,
              message: '${entry.value.name}成绩“$valueText”不是 0～100 的数值',
            ),
          );
          bad = true;
          break;
        }
        scores[entry.value.id] = value;
      }
      if (bad) continue;
      if (scores.isEmpty) {
        // 全空学生不能靠成绩导入悄悄加入数据库，否则列表中没有管理入口。
        errors.add(
          CsvRowError(
            line: line,
            message: '学号 $studentNo 的全部课程成绩均为空；请至少录入一门成绩，或使用“新增学生”完整建档',
          ),
        );
        continue;
      }

      seen.add(studentNo);
      rows.add(
        CsvStudentRow(
          line: line,
          studentNo: studentNo,
          name: name,
          age: age,
          className: className.isEmpty ? '未分班' : className,
          scores: Map<int, double>.unmodifiable(scores),
        ),
      );
    }
    return CsvParseResult(rows: rows, errors: errors, total: total);
  }

  /// 还原本系统为了防止表格公式注入而添加的前导单引号。
  static String _restoreSpreadsheetText(String value) {
    if (value.length < 2 || !value.startsWith("'")) return value;
    final original = value.substring(1);
    final protected =
        original.startsWith('\t') ||
        original.startsWith('\r') ||
        RegExp(r'^\s*[=+\-@]').hasMatch(original);
    return protected ? original : value;
  }

  /// 按完整 CSV 记录切分文件，支持引号字段内的逗号、双引号与换行。
  static List<({List<String> cells, int line})> _records(String text) {
    final result = <({List<String> cells, int line})>[];
    var cells = <String>[];
    final buffer = StringBuffer();
    var inQuotes = false;
    var line = 1;
    var recordLine = 1;

    void finishCell() {
      cells.add(buffer.toString());
      buffer.clear();
    }

    void finishRecord() {
      finishCell();
      result.add((cells: List<String>.unmodifiable(cells), line: recordLine));
      cells = <String>[];
    }

    for (var i = 0; i < text.length; i++) {
      final char = text[i];
      if (inQuotes) {
        if (char == '"') {
          if (i + 1 < text.length && text[i + 1] == '"') {
            buffer.write('"');
            i++;
          } else {
            inQuotes = false;
          }
        } else {
          buffer.write(char);
          if (char == '\n' ||
              (char == '\r' && (i + 1 >= text.length || text[i + 1] != '\n'))) {
            line++;
          }
        }
        continue;
      }
      if (char == '"') {
        inQuotes = true;
      } else if (char == ',') {
        finishCell();
      } else if (char == '\n' || char == '\r') {
        finishRecord();
        if (char == '\r' && i + 1 < text.length && text[i + 1] == '\n') i++;
        line++;
        recordLine = line;
      } else {
        buffer.write(char);
      }
    }
    if (inQuotes) {
      throw FormatException('第 $recordLine 行存在未闭合的引号');
    }
    if (buffer.isNotEmpty || cells.isNotEmpty) finishRecord();
    return result;
  }

  /// 按 CSV 规则切分一行：逗号分隔，双引号包裹，连续两个双引号表示一个引号。
  static List<String> splitLine(String line) {
    final records = _records(line);
    return records.isEmpty ? const <String>[''] : records.first.cells;
  }
}

/// 一行合法的导入数据。
class CsvStudentRow {
  const CsvStudentRow({
    required this.line,
    required this.studentNo,
    required this.name,
    required this.age,
    required this.className,
    required this.scores,
  });

  final int line;
  final String studentNo;
  final String name;
  final int age;
  final String className;
  final Map<int, double> scores;
}

/// 一行错误数据及原因。
class CsvRowError {
  const CsvRowError({required this.line, required this.message});

  final int line;
  final String message;
}

/// 解析结果。
class CsvParseResult {
  const CsvParseResult({
    required this.rows,
    required this.errors,
    required this.total,
  });

  final List<CsvStudentRow> rows;
  final List<CsvRowError> errors;
  final int total;

  bool get hasData => rows.isNotEmpty;
}

/// 导入结果统计。
class CsvImportResult {
  const CsvImportResult({
    required this.inserted,
    required this.updated,
    required this.skipped,
    required this.failed,
  });

  final int inserted;
  final int updated;
  final int skipped;
  final int failed;

  int get changed => inserted + updated;

  @override
  String toString() => '新增 $inserted、更新 $updated、跳过 $skipped、失败 $failed';
}
