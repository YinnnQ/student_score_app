import 'entities.dart';

/// 短板诊断结果：某位学生在某门课程上的相对薄弱程度。
class WeaknessInfo {
  const WeaknessInfo({
    required this.course,
    required this.score,
    required this.classAverage,
    required this.delta,
    required this.zScore,
    required this.suggestion,
  });

  final Course course;
  final double score;
  final double classAverage;

  /// 与班级平均分之差（负值表示低于班级平均）。
  final double delta;

  /// 标准分：相对班级的偏离程度，z = (x - μ) / σ。
  final double zScore;
  final String suggestion;
}

/// 分数段类别：用于给分数段图表与图例统一配色。
enum ScoreBandKind { fail, pass, medium, good, excellent }

/// 一个分数段定义。
///
/// [label] 用于图表横轴（如 `<60`、`60-69`），[name] 用于图例（如 `不及格`、`及格`）。
/// 分数段随及格线动态生成，避免及格线调整后图例口径仍停留在 60 分。
class ScoreBand {
  const ScoreBand({
    required this.kind,
    required this.label,
    required this.name,
  });

  final ScoreBandKind kind;
  final String label;
  final String name;
}

/// 成绩趋势预测结果（一元线性回归）。
class TrendInfo {
  const TrendInfo({
    required this.history,
    required this.slope,
    required this.r2,
    required this.predicted,
    required this.label,
    required this.direction,
  });

  /// 历次考试平均分（按考试顺序）。
  final List<double> history;

  /// 回归斜率：每次考试平均变化的分值。
  final double slope;

  /// 决定系数，衡量线性拟合可信度。
  final double r2;

  /// 下一次考试平均分的预测值。
  final double predicted;

  /// 文字标签：稳步上升 / 略有上升 / 基本持平 / 略有下滑 / 明显下滑。
  final String label;

  /// 方向：1 上升、0 持平、-1 下滑。
  final int direction;
}

/// 单个风险因子：名称、权重、得分（0～100，越高越危险）与判定说明。
class RiskFactor {
  const RiskFactor({
    required this.name,
    required this.weight,
    required this.score,
    required this.detail,
  });

  final String name;
  final double weight;
  final int score;
  final String detail;
}

/// 学业预警结果：四因子加权风险分 0～100、等级、因子明细与干预建议。
class RiskInfo {
  const RiskInfo({
    required this.score,
    required this.level,
    required this.reasons,
    required this.factors,
    required this.suggestions,
    this.suggestion = '',
  });

  final double score;

  /// 0 低风险、1 中风险、2 高风险。
  final int level;
  final List<String> reasons;

  /// 四因子明细：平均分水平、成绩趋势、不及格占比、最低单科。
  final List<RiskFactor> factors;

  /// 多条可执行的干预建议。
  final List<String> suggestions;

  /// 兼容旧调用的单条建议（取干预建议首项）。
  final String suggestion;

  static const RiskInfo none = RiskInfo(
    score: 0,
    level: 0,
    reasons: <String>[],
    factors: <RiskFactor>[],
    suggestions: <String>[],
    suggestion: '',
  );
}

/// 单个学生的完整分析结果（由 AnalyticsService 计算，Provider 缓存）。
class StudentAnalysis {
  const StudentAnalysis({
    required this.student,
    required this.examAverages,
    required this.currentScores,
    required this.average,
    required this.weightedAverage,
    required this.grade,
    required this.passed,
    required this.trend,
    required this.risk,
    required this.weaknesses,
    required this.rank,
    required this.minScore,
    required this.minCourse,
    required this.failCount,
  });

  final Student student;

  /// 历次考试平均分：examId -> 平均分。
  final Map<int, double> examAverages;

  /// 当前考试的课程成绩：courseId -> 分数。
  final Map<int, double> currentScores;

  /// 当前考试算术平均分（主指标）。
  final double average;

  /// 学分加权平均分（辅助指标）。
  final double weightedAverage;
  final String grade;
  final bool passed;
  final TrendInfo trend;
  final RiskInfo risk;
  final List<WeaknessInfo> weaknesses;
  final int rank;
  final double minScore;
  final String minCourse;

  /// 当前考试不及格课程门数。
  final int failCount;

  double scoreOf(int courseId) => currentScores[courseId] ?? 0;
}

/// 班级整体统计。
class ClassStats {
  const ClassStats({
    required this.total,
    required this.average,
    required this.median,
    required this.stdDev,
    required this.highest,
    required this.lowest,
    required this.passCount,
    required this.excellentCount,
    required this.passRate,
    required this.excellentRate,
    required this.distribution,
  });

  final int total;
  final double average;
  final double median;
  final double stdDev;
  final double highest;
  final double lowest;
  final int passCount;
  final int excellentCount;
  final double passRate;
  final double excellentRate;

  /// 分数段分布：键为随及格线生成的区间标签，如 `<60` / `60-69` / `70-79` / `80-89` / `90-100`。
  final Map<String, int> distribution;

  ClassStats.empty()
    : total = 0,
      average = 0,
      median = 0,
      stdDev = 0,
      highest = 0,
      lowest = 0,
      passCount = 0,
      excellentCount = 0,
      passRate = 0,
      excellentRate = 0,
      distribution = const <String, int>{};
}

/// 单门课程的统计结果。
class CourseStat {
  const CourseStat({
    required this.course,
    required this.average,
    required this.highest,
    required this.lowest,
    required this.stdDev,
    required this.passRate,
    required this.count,
  });

  final Course course;
  final double average;
  final double highest;
  final double lowest;
  final double stdDev;
  final double passRate;
  final int count;
}

/// 预警汇总：高/中/低风险人数。
class RiskSummary {
  const RiskSummary({
    required this.high,
    required this.middle,
    required this.low,
  });

  final int high;
  final int middle;
  final int low;
}
