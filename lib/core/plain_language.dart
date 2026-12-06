/// 把统计结果翻译成普通用户（包括非理工科读者）能直接读懂的文案。
///
/// 界面上不再展示回归公式、R²、斜率、截距、标准分等术语，
/// 统一通过这些函数转成“趋势 / 变化 / 可信度”的生活化表达；
/// 具体算法仍保留在代码与课程设计报告中，不进入日常界面。
library;

/// 预测可信度的三档标签。
String trendConfidenceLabel(double r2) {
  if (r2 >= 0.85) return '高';
  if (r2 >= 0.6) return '中';
  return '参考';
}

/// 把每次考试的净变化量转成“每次大约提高 / 下降多少分”。
String trendChangeText(double slope) {
  if (slope.abs() < 0.05) return '基本保持平稳';
  final value = slope.abs().toStringAsFixed(1);
  return slope > 0 ? '每次大约提高 $value 分' : '每次大约下降 $value 分';
}

/// 把单科与班均的差值转成“低于班均多少分”的通俗表达。
String gapToClassAverageText(double delta) {
  if (delta.abs() < 0.05) return '与班均基本持平';
  final value = delta.abs().toStringAsFixed(1);
  return delta < 0 ? '低于班均 $value 分' : '高于班均 $value 分';
}
