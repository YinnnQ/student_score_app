import 'package:flutter_test/flutter_test.dart';
import 'package:student_score_app/models/entities.dart';
import 'package:student_score_app/services/csv_import_service.dart';

void main() {
  const math = Course(id: 1, name: '高等数学', credit: 4);
  const english = Course(id: 2, name: '大学英语', credit: 3);
  const courses = [math, english];

  String csv(List<String> lines) => lines.join('\n');

  group('CSV 解析', () {
    test('解析带 BOM 与课程学分后缀的标准成绩单', () {
      final content = csv([
        '\uFEFF排名,学号,姓名,年龄,班级,高等数学(学分4.0),大学英语(学分3.0),平均分',
        '1,20230309430301,陈嘉怡,20,23人工智能2班,96.8,85.5,91.15',
      ]);
      final result = CsvImportService.parse(content, courses);
      expect(result.errors, isEmpty);
      expect(result.rows, hasLength(1));
      expect(result.total, 1);
      final row = result.rows.first;
      expect(row.studentNo, '20230309430301');
      expect(row.name, '陈嘉怡');
      expect(row.age, 20);
      expect(row.className, '23人工智能2班');
      expect(row.scores[math.id], 96.8);
      expect(row.scores[english.id], 85.5);
    });

    test('引号包裹的姓名中的逗号不会被拆列', () {
      final content = csv([
        '学号,姓名,年龄,班级,高等数学,大学英语',
        '20230309430302,"王,五",20,测试班,80,90',
      ]);
      final result = CsvImportService.parse(content, courses);
      expect(result.errors, isEmpty);
      expect(result.rows.single.name, '王,五');
      expect(result.rows.single.scores[math.id], 80);
    });

    test('表头缺少必要列时整体报错', () {
      final content = csv(['学号,年龄,高等数学,大学英语', '20230309430302,20,80,90']);
      final result = CsvImportService.parse(content, courses);
      expect(result.rows, isEmpty);
      expect(result.errors.single.message, contains('姓名'));
    });

    test('没有任何课程列时整体报错', () {
      final content = csv(['学号,姓名,年龄,班级', '20230309430302,张三,20,测试班']);
      final result = CsvImportService.parse(content, courses);
      expect(result.rows, isEmpty);
      expect(result.errors.single.message, contains('课程列'));
    });

    test('成绩越界的行被标记为错误并跳过', () {
      final content = csv([
        '学号,姓名,年龄,班级,高等数学,大学英语',
        '20230309430302,张三,20,测试班,120,90',
        '20230309430303,李四,21,测试班,88,90',
      ]);
      final result = CsvImportService.parse(content, courses);
      expect(result.rows, hasLength(1));
      expect(result.rows.single.name, '李四');
      expect(result.errors.single.line, 2);
      expect(result.errors.single.message, contains('不是 0～100 的数值'));
    });

    test('年龄越界的行被标记为错误', () {
      final content = csv([
        '学号,姓名,年龄,班级,高等数学,大学英语',
        '20230309430302,张三,14,测试班,80,90',
      ]);
      final result = CsvImportService.parse(content, courses);
      expect(result.rows, isEmpty);
      expect(result.errors.single.message, contains('15～60'));
    });

    test('文件内学号重复时后一行报错', () {
      final content = csv([
        '学号,姓名,年龄,班级,高等数学,大学英语',
        '20230309430302,张三,20,测试班,80,90',
        '20230309430302,张三,20,测试班,85,92',
      ]);
      final result = CsvImportService.parse(content, courses);
      expect(result.rows, hasLength(1));
      expect(result.errors.single.message, contains('重复'));
    });

    test('导出文件末尾的说明行被忽略', () {
      final content = csv([
        '学号,姓名,年龄,班级,高等数学,大学英语',
        '20230309430302,张三,20,测试班,80,90',
        '',
        '导出时间,2026-12-01 15:00:00',
        '考试场次,期末考试',
        '统计口径,平均分为本次考试各科算术平均',
      ]);
      final result = CsvImportService.parse(content, courses);
      expect(result.rows, hasLength(1));
      expect(result.total, 1);
      expect(result.errors, isEmpty);
    });

    test('空文件返回明确错误', () {
      final result = CsvImportService.parse('   ', courses);
      expect(result.rows, isEmpty);
      expect(result.errors.single.message, contains('为空'));
    });

    test('缺少学号或姓名的行被跳过', () {
      final content = csv([
        '学号,姓名,年龄,班级,高等数学,大学英语',
        ',张三,20,测试班,80,90',
        '20230309430303,,20,测试班,80,90',
      ]);
      final result = CsvImportService.parse(content, courses);
      expect(result.rows, isEmpty);
      expect(result.errors, hasLength(2));
    });
  });

  group('CSV 行切分', () {
    test('普通逗号分隔', () {
      expect(CsvImportService.splitLine('a,b,c'), ['a', 'b', 'c']);
    });

    test('引号内的逗号与转义引号', () {
      expect(CsvImportService.splitLine('"a,b",c'), ['a,b', 'c']);
      expect(CsvImportService.splitLine('"a""b",c'), ['a"b', 'c']);
    });

    test('空字段保留', () {
      expect(CsvImportService.splitLine('a,,c'), ['a', '', 'c']);
    });
  });
}
