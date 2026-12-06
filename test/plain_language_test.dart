import 'package:flutter_test/flutter_test.dart';
import 'package:student_score_app/core/plain_language.dart';

/// 人话文案单元测试：确保术语翻译稳定，并且不会把统计黑话带回界面。
void main() {
  group('预测可信度', () {
    test('按稳定性分为高 / 中 / 参考三档', () {
      expect(trendConfidenceLabel(0.95), '高');
      expect(trendConfidenceLabel(0.85), '高');
      expect(trendConfidenceLabel(0.7), '中');
      expect(trendConfidenceLabel(0.6), '中');
      expect(trendConfidenceLabel(0.4), '参考');
      expect(trendConfidenceLabel(0), '参考');
    });
  });

  group('趋势变化', () {
    test('上升、下降与平稳使用生活化表达', () {
      expect(trendChangeText(1.2), '每次大约提高 1.2 分');
      expect(trendChangeText(0.04), '基本保持平稳');
      expect(trendChangeText(-2.35), '每次大约下降 2.4 分');
    });

    test('与班均差距使用“高于 / 低于”而不是标准分', () {
      expect(gapToClassAverageText(-5.5), '低于班均 5.5 分');
      expect(gapToClassAverageText(3.2), '高于班均 3.2 分');
      expect(gapToClassAverageText(0), '与班均基本持平');
    });
  });
}
