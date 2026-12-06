import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:student_score_app/ui/widgets/charts.dart';

/// 图表为自绘 CustomPaint，默认对读屏器是空白。
/// 这里锁定新增的语义标签，防止后续改动把无障碍支持改没。
void main() {
  Widget host(Widget child) => MaterialApp(
    home: Scaffold(body: Center(child: child)),
  );

  testWidgets('柱状图暴露各柱子标签与数值', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      host(
        BarChart(
          bars: const [
            ChartBar(label: '60-69', value: 3, color: Colors.orange),
            ChartBar(label: '90-100', value: 3, color: Colors.green),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel(RegExp('柱状图')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('60-69 3')), findsOneWidget);
    handle.dispose();
  });

  testWidgets('环形图暴露分段与合计', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      host(
        DonutChart(
          segments: const [
            ChartSegment(label: 'A 级', value: 3, color: Colors.green),
            ChartSegment(label: 'F 级', value: 1, color: Colors.red),
          ],
          centerTitle: '学生人数',
          centerValue: '4',
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel(RegExp('环形图')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('合计 4 人')), findsOneWidget);
    handle.dispose();
  });

  testWidgets('折线图语义包含预测值', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      host(
        LineChart(
          points: const [
            ChartPoint(label: '期末考试', value: 77.79),
            ChartPoint(label: '模拟考', value: 76.4),
          ],
          prediction: const ChartPrediction(value: 77.5),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel(RegExp('折线图')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('预测 77.5')), findsOneWidget);
    handle.dispose();
  });

  testWidgets('进度条把 0~1 数值暴露为百分比', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      host(
        const SizedBox(
          width: 200,
          child: ProgressBar(value: 0.92, semanticsLabel: '人工智能导论'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel(RegExp('人工智能导论')), findsOneWidget);
    final node = tester.getSemantics(find.byType(ProgressBar));
    expect(node.value, '92%');
    handle.dispose();
  });
}
