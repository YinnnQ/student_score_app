import 'package:student_score_app/ui/widgets/charts.dart';
import 'package:path/path.dart' as p;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:student_score_app/models/analysis.dart';
import 'package:student_score_app/models/entities.dart';
import 'package:student_score_app/services/export_service.dart';
import 'package:student_score_app/ui/widgets/common.dart';

void main() {
  group('CSV 导出', () {
    test('包含表头、BOM 与学生数据', () {
      const course = Course(id: 1, name: '高等数学', credit: 4);
      const exam = Exam(id: 3, name: '期末考试', date: '2026-11-27', seq: 3);
      final analysis = StudentAnalysis(
        student: const Student(
          id: 1,
          studentNo: '20230309430301',
          name: '陈嘉怡',
          age: 20,
          className: '23人工智能2班',
        ),
        examAverages: const {1: 92.74},
        currentScores: const {1: 96.8},
        average: 96.8,
        weightedAverage: 96.9,
        grade: 'A',
        passed: true,
        trend: const TrendInfo(
          history: [92.74, 94.74, 94.46],
          slope: 0.86,
          r2: 0.92,
          predicted: 95.7,
          label: '略有上升',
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
        minScore: 85.5,
        minCourse: '大学英语',
        failCount: 0,
      );

      final csv = ExportService.buildCsv(
        analyses: [analysis],
        courses: const [course],
        exams: const [exam],
      );
      expect(csv.startsWith('\uFEFF'), isTrue);
      expect(csv.contains('排名,学号,姓名'), isTrue);
      expect(csv.contains('陈嘉怡'), isTrue);
      expect(csv.contains('20230309430301'), isTrue);
      expect(csv.contains('高等数学(学分4.0)'), isTrue);
      expect(csv.contains('低风险'), isTrue);
      expect(csv.contains('期末考试'), isTrue);
    });
  });

  group('界面组件', () {
    testWidgets('等级徽标显示等级字母', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(child: GradeBadge(grade: 'A')),
          ),
        ),
      );
      expect(find.text('A'), findsOneWidget);
    });

    testWidgets('统计卡片显示标签与数值', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatTile(
              label: '班级平均分',
              value: '77.79',
              icon: Icons.functions_rounded,
              color: Colors.blue,
            ),
          ),
        ),
      );
      expect(find.text('班级平均分'), findsOneWidget);
      expect(find.text('77.79'), findsOneWidget);
    });

    testWidgets('空状态显示提示文字与操作按钮', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: EmptyState(
              title: '暂无学生数据',
              message: '点击新增学生录入第一条记录',
              action: FilledButton(onPressed: () {}, child: const Text('新增学生')),
            ),
          ),
        ),
      );
      expect(find.text('暂无学生数据'), findsOneWidget);
      expect(find.text('新增学生'), findsOneWidget);
    });
  });

  group('CSV 进阶', () {
    StudentAnalysis build(String name, double avg, int riskLevel) {
      return StudentAnalysis(
        student: Student(
          id: 1,
          studentNo: '20230309430301',
          name: name,
          age: 20,
          className: '23人工智能2班',
        ),
        examAverages: const {1: 90.0},
        currentScores: const {1: 90.0},
        average: avg,
        weightedAverage: avg,
        grade: 'A',
        passed: true,
        trend: const TrendInfo(
          history: [90, 90, 90],
          slope: 0,
          r2: 1,
          predicted: 90,
          label: '基本持平',
          direction: 0,
        ),
        risk: RiskInfo(
          score: riskLevel * 50.0,
          level: riskLevel,
          reasons: const [],
          factors: const [],
          suggestions: const [],
          suggestion: '',
        ),
        weaknesses: const [],
        rank: 1,
        minScore: 90,
        minCourse: '高等数学',
        failCount: 0,
      );
    }

    const course = Course(id: 1, name: '高等数学', credit: 4);
    const exam = Exam(id: 1, name: '期末考试', date: '2026-11-27', seq: 1);

    test('含逗号与引号的字段会被正确转义', () {
      final csv = ExportService.buildCsv(
        analyses: [build('王,五', 90, 0)],
        courses: const [course],
        exams: const [exam],
      );
      expect(csv.contains('"王,五"'), isTrue);
    });

    test('空学生列表只输出表头与说明行', () {
      final csv = ExportService.buildCsv(
        analyses: const [],
        courses: const [course],
        exams: const [exam],
      );
      expect(csv.contains('排名,学号,姓名'), isTrue);
      expect(csv.contains('导出时间'), isTrue);
      expect(csv.contains('王,五'), isFalse);
    });

    test('B2 页脚使用当前考试而不是最后一场考试', () {
      const midterm = Exam(id: 2, name: '期中考试', date: '2026-10-30', seq: 2);
      const finalExam = Exam(id: 3, name: '期末考试', date: '2026-11-27', seq: 3);
      final csv = ExportService.buildCsv(
        analyses: [build('导出当前考试', 88, 0)],
        courses: const [course],
        exams: const [midterm, finalExam],
        currentExam: midterm,
      );
      expect(csv.contains('考试场次,期中考试'), isTrue);
      expect(csv.contains('考试场次,期末考试'), isFalse);
    });

    test('三种风险等级的文案都能输出', () {
      final csv = ExportService.buildCsv(
        analyses: [build('甲', 95, 0), build('乙', 70, 1), build('丙', 45, 2)],
        courses: const [course],
        exams: const [exam],
      );
      expect(csv.contains('低风险'), isTrue);
      expect(csv.contains('中风险'), isTrue);
      expect(csv.contains('高风险'), isTrue);
    });

    test('导出 CSV 与保存备份会写入指定目录', () async {
      final dir = Directory(
        p.join('test_tmp', 'export_${DateTime.now().microsecondsSinceEpoch}'),
      );
      await dir.create(recursive: true);
      ExportService.overrideDirectory(dir.path);
      try {
        final path = await ExportService.exportCsv(
          analyses: [build('导出测试', 88, 0)],
          courses: const [course],
          exams: const [exam],
          className: '23人工智能2班',
          currentExam: exam,
        );
        expect(p.basename(path), contains('23人工智能2班'));
        expect(p.basename(path), contains('期末考试'));
        expect(await File(path).exists(), isTrue);
        final bytes = await File(path).readAsBytes();
        expect(bytes.take(3).toList(), [0xEF, 0xBB, 0xBF]);
        final content = await File(path).readAsString();
        expect(content.contains('导出测试'), isTrue);

        final backupPath = await ExportService.saveBackup('{"students":[]}');
        expect(await File(backupPath).exists(), isTrue);
        final latest = await ExportService.latestBackup();
        expect(latest, isNotNull);
        expect(latest!.path, backupPath);
      } finally {
        ExportService.overrideDirectory(null);
        if (await dir.exists()) {
          await dir.delete(recursive: true);
        }
      }
    });
  });

  group('界面组件补充', () {
    testWidgets('风险徽标显示等级文字', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: Center(child: RiskChip(level: 2, score: 100))),
        ),
      );
      expect(find.textContaining('高风险'), findsOneWidget);
    });

    testWidgets('自绘柱状图与环形图可以正常渲染', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                SizedBox(
                  height: 160,
                  child: BarChart(
                    bars: const [
                      ChartBar(label: '0-59', value: 1, color: Colors.red),
                      ChartBar(label: '60-69', value: 3, color: Colors.orange),
                    ],
                  ),
                ),
                DonutChart(
                  segments: const [
                    ChartSegment(label: 'A', value: 3, color: Colors.green),
                    ChartSegment(label: 'B', value: 2, color: Colors.blue),
                  ],
                  size: 120,
                  centerValue: '5',
                  centerTitle: '人数',
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 800));
      expect(tester.takeException(), isNull);
    });
  });
}
