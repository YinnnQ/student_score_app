import 'dart:math' as math;

import '../models/analysis.dart';
import '../models/entities.dart';

/// 业务算法服务：统计计算、成绩等级、趋势预测、学业预警、短板诊断。
///
/// 本类不依赖 Flutter 与数据库，全部为纯函数，可直接在单元测试中验证，
/// 也便于在报告中说明算法实现。
class AnalyticsService {
  AnalyticsService._();

  // ---------------------------------------------------------------------------
  // 基础统计
  // ---------------------------------------------------------------------------

  /// 算术平均分；空集合返回 0。
  static double mean(Iterable<double> values) {
    if (values.isEmpty) return 0;
    var sum = 0.0;
    var count = 0;
    for (final v in values) {
      sum += v;
      count++;
    }
    return sum / count;
  }

  /// 中位数。
  static double median(Iterable<double> values) {
    final list = values.toList()..sort();
    if (list.isEmpty) return 0;
    final mid = list.length ~/ 2;
    if (list.length.isOdd) return list[mid];
    return (list[mid - 1] + list[mid]) / 2;
  }

  /// 总体标准差。
  static double stdDev(Iterable<double> values) {
    final list = values.toList();
    if (list.isEmpty) return 0;
    final m = mean(list);
    final variance =
        list.fold<double>(0, (acc, v) => acc + (v - m) * (v - m)) / list.length;
    return math.sqrt(variance);
  }

  /// 保留两位小数（用于展示与报告复算）。
  static double round2(double v) => (v * 100).roundToDouble() / 100;

  /// 等级判定：A≥90、B≥80、C≥70、D≥及格线、F<及格线。
  ///
  /// 注意边界：及格线为 60 时，59.9 判 F、60 判 D，取决于 `>=`。
  static String gradeOf(double average, double passingLine) {
    if (average >= 90) return 'A';
    if (average >= 80) return 'B';
    if (average >= 70) return 'C';
    if (average >= passingLine) return 'D';
    return 'F';
  }

  static bool isPassing(double average, double passingLine) =>
      average >= passingLine;

  /// 学分加权平均分：Σ(成绩×学分) / Σ学分。
  static double weightedAverage(Map<Course, double> courseScores) {
    var totalCredit = 0.0;
    var weighted = 0.0;
    courseScores.forEach((course, score) {
      totalCredit += course.credit;
      weighted += score * course.credit;
    });
    if (totalCredit == 0) return 0;
    return weighted / totalCredit;
  }

  /// 根据当前及格线生成分数段定义。
  ///
  /// 第一个区间为 `<及格线`，随后是 `及格线-69`、`70-79`、`80-89`、`90-100`。
  /// 及格线恰好为 70 时 D 等级已不可能出现（C 等级优先），因此不再生成空的
  /// `70-69` 区间，避免图表出现不合理的标签。
  static List<ScoreBand> scoreBands(double passingLine) {
    final line = passingLine.clamp(0.0, 100.0).toDouble();
    final lineLabel = line == line.roundToDouble()
        ? line.toStringAsFixed(0)
        : line.toStringAsFixed(1);
    return List<ScoreBand>.unmodifiable(<ScoreBand>[
      ScoreBand(kind: ScoreBandKind.fail, label: '<$lineLabel', name: '不及格'),
      if (line < 70)
        ScoreBand(kind: ScoreBandKind.pass, label: '$lineLabel-69', name: '及格'),
      const ScoreBand(kind: ScoreBandKind.medium, label: '70-79', name: '中等'),
      const ScoreBand(kind: ScoreBandKind.good, label: '80-89', name: '良好'),
      const ScoreBand(
        kind: ScoreBandKind.excellent,
        label: '90-100',
        name: '优秀',
      ),
    ]);
  }

  /// 分数段分布，边界随当前及格线变化。
  static Map<String, int> distribution(
    Iterable<double> averages, {
    double passingLine = 60,
  }) {
    final bands = scoreBands(passingLine);
    final result = <String, int>{for (final band in bands) band.label: 0};
    final line = passingLine.clamp(0.0, 100.0).toDouble();
    for (final a in averages) {
      final String key;
      if (a < line) {
        key = bands.first.label;
      } else if (a < 70 && line < 70) {
        key = bands[1].label;
      } else if (a < 80) {
        key = bands.firstWhere((b) => b.kind == ScoreBandKind.medium).label;
      } else if (a < 90) {
        key = bands.firstWhere((b) => b.kind == ScoreBandKind.good).label;
      } else {
        key = bands.firstWhere((b) => b.kind == ScoreBandKind.excellent).label;
      }
      result[key] = result[key]! + 1;
    }
    return result;
  }

  // ---------------------------------------------------------------------------
  // 智能分析算法一：一元线性回归趋势预测
  // ---------------------------------------------------------------------------

  /// 对按时间顺序排列的平均分做最小二乘拟合，预测下一次考试的平均分。
  ///
  /// 模型：y = a + b·x，其中 x 为考试次序 1..n，
  /// b = Σ((xi - x̄)(yi - ȳ)) / Σ(xi - x̄)²，a = ȳ - b·x̄。
  static TrendInfo trendOf(List<double> history) {
    if (history.isEmpty) {
      return const TrendInfo(
        history: <double>[],
        slope: 0,
        r2: 0,
        predicted: 0,
        label: '数据不足',
        direction: 0,
      );
    }
    final n = history.length;
    final xs = List<double>.generate(n, (i) => (i + 1).toDouble());
    final mx = mean(xs);
    final my = mean(history);
    var sxx = 0.0;
    var sxy = 0.0;
    for (var i = 0; i < n; i++) {
      sxx += (xs[i] - mx) * (xs[i] - mx);
      sxy += (xs[i] - mx) * (history[i] - my);
    }
    final slope = sxx == 0 ? 0.0 : sxy / sxx;
    final intercept = my - slope * mx;
    final predicted = slope * (n + 1) + intercept;

    // 决定系数 R²，衡量直线对数据点的解释程度。
    var ssTot = 0.0;
    var ssRes = 0.0;
    for (var i = 0; i < n; i++) {
      final fit = slope * xs[i] + intercept;
      ssTot += (history[i] - my) * (history[i] - my);
      ssRes += (history[i] - fit) * (history[i] - fit);
    }
    final r2 = ssTot == 0 ? 1.0 : 1 - ssRes / ssTot;

    String label;
    int direction;
    if (slope >= 2) {
      label = '稳步上升';
      direction = 1;
    } else if (slope >= 0.5) {
      label = '略有上升';
      direction = 1;
    } else if (slope > -0.5) {
      label = '基本持平';
      direction = 0;
    } else if (slope > -2) {
      label = '略有下滑';
      direction = -1;
    } else {
      label = '明显下滑';
      direction = -1;
    }

    return TrendInfo(
      history: List<double>.unmodifiable(history),
      slope: slope,
      r2: r2,
      predicted: predicted,
      label: label,
      direction: direction,
    );
  }

  /// 预测值的近似波动区间（约 95%），用于折线图阴影带。
  ///
  /// 使用回归残差标准误计算；样本少于 3 次或残差为 0 时无法估计波动，
  /// 返回 null，图表只绘制预测虚线与预测点。
  static ({double low, double high})? predictionBand(List<double> history) {
    final n = history.length;
    if (n < 3) return null;
    final trend = trendOf(history);
    final xs = List<double>.generate(n, (i) => (i + 1).toDouble());
    final mx = mean(xs);
    final intercept = trend.predicted - trend.slope * (n + 1);
    var ssRes = 0.0;
    var sxx = 0.0;
    for (var i = 0; i < n; i++) {
      final fit = trend.slope * xs[i] + intercept;
      ssRes += (history[i] - fit) * (history[i] - fit);
      sxx += (xs[i] - mx) * (xs[i] - mx);
    }
    final residualStd = math.sqrt(ssRes / (n - 2));
    if (residualStd <= 1e-9 || sxx <= 0) return null;
    final xNext = n + 1.0;
    final standardError =
        residualStd * math.sqrt(1 + 1 / n + (xNext - mx) * (xNext - mx) / sxx);
    final margin = 1.96 * standardError;
    final low = math.max(0.0, trend.predicted - margin);
    final high = math.min(100.0, trend.predicted + margin);
    if (high - low < 0.05) return null;
    return (low: low, high: high);
  }

  // ---------------------------------------------------------------------------
  // 智能分析算法二：加权规则的学业预警
  // ---------------------------------------------------------------------------

  // 四因子权重：平均分水平 0.40、成绩趋势 0.30、不及格占比 0.20、最低单科 0.10。
  static const double weightAverage = 0.40;
  static const double weightTrend = 0.30;
  static const double weightFailing = 0.20;
  static const double weightMinScore = 0.10;

  /// 风险等级阈值：≥70 高风险，30～69 中风险，<30 低风险。
  static const int highThreshold = 70;
  static const int mediumThreshold = 30;

  /// 及格线附近的缓冲区（分），落在 [passLine, passLine+10) 视为临界。
  static const double borderlineBuffer = 10;

  /// 四因子加权学业预警：每个因子独立打分（0～100，越高越危险），
  /// 按权重加权得到风险分，并依据命中因子动态生成干预建议。
  ///
  /// | 因子 | 权重 | 打分规则 |
  /// | 平均分水平 | 0.40 | 低于及格线 100；及格线～+10 为 60；其余 0 |
  /// | 成绩趋势 | 0.30 | 下降 100；平稳/数据不足 30；上升 0 |
  /// | 不及格占比 | 0.20 | 不及格门数 / 课程总数 × 100 |
  /// | 最低单科 | 0.10 | <40 为 100；<及格线为 50；其余 0 |
  static RiskInfo riskOf({
    required double average,
    required double predicted,
    required double slope,
    required double minScore,
    required int failCount,
    required List<double> history,
    required double passingLine,
    required int totalCourses,
    required int trendDirection,
  }) {
    final suggestions = <String>[];

    // 因子 1：平均分水平
    final int averageFactorScore;
    final String averageDetail;
    if (average < passingLine) {
      averageFactorScore = 100;
      averageDetail =
          '平均分 ${average.toStringAsFixed(1)} 低于及格线 ${passingLine.toStringAsFixed(0)} 分';
      suggestions.add('平均分未达及格线，建议优先巩固基础知识点，并安排一次补测检验效果');
    } else if (average < passingLine + borderlineBuffer) {
      averageFactorScore = 60;
      averageDetail =
          '平均分 ${average.toStringAsFixed(1)} 处于及格线附近'
          '（${passingLine.toStringAsFixed(0)}～${(passingLine + borderlineBuffer).toStringAsFixed(0)} 分）';
      suggestions.add('平均分处于临界区间，稍有波动即可能不及格，建议保持每周固定复习');
    } else {
      averageFactorScore = 0;
      averageDetail = '平均分 ${average.toStringAsFixed(1)} 稳定高于及格线';
    }

    // 因子 2：成绩趋势（数据不足时按平稳处理）
    final int trendFactorScore;
    final String trendDetail;
    if (history.length < 2) {
      trendFactorScore = 30;
      trendDetail = '成绩记录少于 2 次，暂无法判断趋势';
    } else if (trendDirection < 0) {
      trendFactorScore = 100;
      trendDetail =
          '成绩呈下降趋势（每次约下降 ${slope.abs().toStringAsFixed(1)} 分），'
          '下次预计 ${predicted.toStringAsFixed(1)} 分';
      suggestions.add('成绩呈下降趋势，建议回溯近期试卷找出失分点，调整学习方法');
    } else if (trendDirection == 0) {
      trendFactorScore = 30;
      trendDetail = '成绩基本平稳，下次预计 ${predicted.toStringAsFixed(1)} 分';
    } else {
      trendFactorScore = 0;
      trendDetail =
          '成绩持续上升（每次约提高 ${slope.abs().toStringAsFixed(1)} 分），'
          '下次预计 ${predicted.toStringAsFixed(1)} 分';
    }

    // 因子 3：不及格课程占比
    final failingFactorScore = totalCourses == 0
        ? 0
        : (failCount / totalCourses * 100).round();
    final failingDetail = totalCourses == 0
        ? '暂无课程记录'
        : '$failCount/$totalCourses 门课程低于及格线（${failingFactorScore.toStringAsFixed(0)}%）';
    if (failCount > 0) {
      suggestions.add('有 $failCount 门课程不及格，建议针对这些课程进行专项练习');
    }

    // 因子 4：最低单科分
    final int minFactorScore;
    final String minDetail;
    if (totalCourses == 0) {
      minFactorScore = 100;
      minDetail = '暂无成绩记录';
    } else if (minScore < 40) {
      minFactorScore = 100;
      minDetail = '最低单科 ${minScore.toStringAsFixed(1)} 分，低于 40 分';
      suggestions.add('最低单科低于 40 分，存在严重知识缺口，建议从基础知识重新梳理');
    } else if (minScore < passingLine) {
      minFactorScore = 50;
      minDetail = '最低单科 ${minScore.toStringAsFixed(1)} 分，未达及格线';
    } else {
      minFactorScore = 0;
      minDetail = '最低单科 ${minScore.toStringAsFixed(1)} 分，全部及格';
    }

    final factors = <RiskFactor>[
      RiskFactor(
        name: '平均分水平',
        weight: weightAverage,
        score: averageFactorScore,
        detail: averageDetail,
      ),
      RiskFactor(
        name: '成绩趋势',
        weight: weightTrend,
        score: trendFactorScore,
        detail: trendDetail,
      ),
      RiskFactor(
        name: '不及格占比',
        weight: weightFailing,
        score: failingFactorScore,
        detail: failingDetail,
      ),
      RiskFactor(
        name: '最低单科',
        weight: weightMinScore,
        score: minFactorScore,
        detail: minDetail,
      ),
    ];

    final riskScore =
        (averageFactorScore * weightAverage +
                trendFactorScore * weightTrend +
                failingFactorScore * weightFailing +
                minFactorScore * weightMinScore)
            .roundToDouble();

    final level = riskScore >= highThreshold
        ? 2
        : riskScore >= mediumThreshold
        ? 1
        : 0;

    if (suggestions.isEmpty) {
      suggestions.add('各项指标正常，建议保持当前学习节奏并尝试拓展提高题');
    }

    return RiskInfo(
      score: riskScore,
      level: level,
      reasons: factors
          .where((f) => f.score > 0)
          .map((f) => f.detail)
          .toList(growable: false),
      factors: List<RiskFactor>.unmodifiable(factors),
      suggestions: List<String>.unmodifiable(suggestions),
      suggestion: suggestions.first,
    );
  }

  // ---------------------------------------------------------------------------
  // 智能分析算法三：基于标准分的短板诊断
  // ---------------------------------------------------------------------------

  /// 课程薄弱环节诊断：z = (x - μ) / σ。
  ///
  /// 判定条件：低于班级均值 3 分以上，或标准分低于 -0.5。
  static List<WeaknessInfo> weaknessesOf({
    required Map<Course, double> courseScores,
    required Map<int, ({double mean, double std})> courseStats,
  }) {
    final result = <WeaknessInfo>[];
    courseScores.forEach((course, value) {
      final stat = courseStats[course.id];
      if (stat == null) return;
      final delta = value - stat.mean;
      final z = stat.std == 0 ? 0.0 : delta / stat.std;
      if (delta <= -3 || z <= -0.5) {
        result.add(
          WeaknessInfo(
            course: course,
            score: value,
            classAverage: stat.mean,
            delta: delta,
            zScore: z,
            suggestion: suggestionFor(course.name),
          ),
        );
      }
    });
    result.sort((a, b) => a.zScore.compareTo(b.zScore));
    return result.take(3).toList(growable: false);
  }

  /// 针对课程给出可执行的改进建议。
  static String suggestionFor(String courseName) {
    switch (courseName) {
      case '高等数学':
        return '按章节重做课后习题，重点突破极限、导数与积分应用，每周完成 2 套基础题。';
      case '大学英语':
        return '每天精读 1 篇短文并记忆 20 个高频词，每周完成 1 次听力与写作专项训练。';
      case '程序设计基础':
        return '对照课堂案例独立重写代码，每周完成 3 道上机题，重点检查边界条件。';
      case '数据结构':
        return '用纸笔手推链表、树、图的插入与遍历过程，完成 2 道综合应用题。';
      case '人工智能导论':
        return '梳理搜索、推理与学习三大知识框架，结合课程案例完成 1 份学习小结。';
      default:
        return '建议课后及时复习，主动向任课教师请教疑难知识点。';
    }
  }

  // ---------------------------------------------------------------------------
  // 汇总分析
  // ---------------------------------------------------------------------------

  /// 对全部学生做一次完整分析，返回按平均分降序排列的结果。
  ///
  /// [scores] 结构：studentId -> examId -> courseId -> 分数。
  static List<StudentAnalysis> analyze({
    required List<Student> students,
    required List<Course> courses,
    required List<Exam> exams,
    required Map<int, Map<int, Map<int, double>>> scores,
    required double passingLine,
    int? currentExamId,
  }) {
    if (students.isEmpty) return const <StudentAnalysis>[];
    final sortedExams = [...exams]..sort((a, b) => a.seq.compareTo(b.seq));
    final targetExam = sortedExams.isEmpty
        ? null
        : (currentExamId == null
              ? sortedExams.last
              : sortedExams.firstWhere(
                  (e) => e.id == currentExamId,
                  orElse: () => sortedExams.last,
                ));
    // 趋势只使用目标考试（含）之前的场次，避免“用未来数据预测过去”。
    final historyExams = targetExam == null
        ? const <Exam>[]
        : sortedExams
              .where((e) => e.seq <= targetExam.seq)
              .toList(growable: false);

    // 1. 先计算每人的当前成绩与历次平均分。
    final drafts = <_StudentDraft>[];
    for (final student in students) {
      final sid = student.id!;
      final studentScores = scores[sid] ?? const <int, Map<int, double>>{};
      final examAverages = <int, double>{};
      for (final exam in historyExams) {
        final values = (studentScores[exam.id] ?? const <int, double>{}).values;
        if (values.isNotEmpty) {
          examAverages[exam.id] = mean(values);
        }
      }
      final currentScores = targetExam == null
          ? const <int, double>{}
          : (studentScores[targetExam.id] ?? const <int, double>{});
      if (currentScores.isEmpty) continue;

      final average = mean(currentScores.values);
      final courseScores = <Course, double>{};
      for (final course in courses) {
        final value = currentScores[course.id];
        if (value != null) courseScores[course] = value;
      }
      drafts.add(
        _StudentDraft(
          student: student,
          examAverages: examAverages,
          currentScores: Map<int, double>.from(currentScores),
          average: average,
          weightedAverage: weightedAverage(courseScores),
          grade: gradeOf(average, passingLine),
          passed: isPassing(average, passingLine),
          minScore: currentScores.values.reduce(math.min),
          minCourse: courses
              .firstWhere(
                (c) =>
                    currentScores[c.id] ==
                    currentScores.values.reduce(math.min),
                orElse: () => courses.first,
              )
              .name,
          failCount: currentScores.values.where((v) => v < passingLine).length,
        ),
      );
    }
    if (drafts.isEmpty) return const <StudentAnalysis>[];

    // 2. 各课程的班级均值与标准差（用于短板诊断的标准分）。
    final courseStats = <int, ({double mean, double std})>{};
    for (final course in courses) {
      final values = drafts
          .map((d) => d.currentScores[course.id])
          .whereType<double>()
          .toList(growable: false);
      if (values.isEmpty) continue;
      courseStats[course.id] = (mean: mean(values), std: stdDev(values));
    }

    // 3. 逐人计算趋势、预警、短板。
    final analyses = <StudentAnalysis>[];
    for (final draft in drafts) {
      final history = <double>[];
      for (final exam in sortedExams) {
        final v = draft.examAverages[exam.id];
        if (v != null) history.add(v);
      }
      final trend = trendOf(history);
      final risk = riskOf(
        average: draft.average,
        predicted: trend.predicted,
        slope: trend.slope,
        minScore: draft.minScore,
        failCount: draft.failCount,
        history: history,
        passingLine: passingLine,
        // 不及格占比只以实际已录入的课程为分母；未录入不是 0 分。
        totalCourses: draft.currentScores.length,
        trendDirection: trend.direction,
      );
      final courseScores = <Course, double>{};
      for (final course in courses) {
        final v = draft.currentScores[course.id];
        if (v != null) courseScores[course] = v;
      }
      final weaknesses = weaknessesOf(
        courseScores: courseScores,
        courseStats: courseStats,
      );
      analyses.add(
        StudentAnalysis(
          student: draft.student,
          examAverages: Map<int, double>.unmodifiable(draft.examAverages),
          currentScores: Map<int, double>.unmodifiable(draft.currentScores),
          average: draft.average,
          weightedAverage: draft.weightedAverage,
          grade: draft.grade,
          passed: draft.passed,
          trend: trend,
          risk: risk,
          weaknesses: weaknesses,
          rank: 0,
          minScore: draft.minScore,
          minCourse: draft.minCourse,
          failCount: draft.failCount,
        ),
      );
    }

    // 4. 按平均分排名（同分同名次）。
    analyses.sort((a, b) => b.average.compareTo(a.average));
    final ranked = <StudentAnalysis>[];
    var lastAverage = double.nan;
    var lastRank = 0;
    for (var i = 0; i < analyses.length; i++) {
      final item = analyses[i];
      final rank = item.average == lastAverage ? lastRank : i + 1;
      lastAverage = item.average;
      lastRank = rank;
      ranked.add(
        StudentAnalysis(
          student: item.student,
          examAverages: item.examAverages,
          currentScores: item.currentScores,
          average: item.average,
          weightedAverage: item.weightedAverage,
          grade: item.grade,
          passed: item.passed,
          trend: item.trend,
          risk: item.risk,
          weaknesses: item.weaknesses,
          rank: rank,
          minScore: item.minScore,
          minCourse: item.minCourse,
          failCount: item.failCount,
        ),
      );
    }
    return ranked;
  }

  /// 班级统计。
  static ClassStats classStats(
    List<StudentAnalysis> analyses,
    double passingLine,
  ) {
    if (analyses.isEmpty) return ClassStats.empty();
    final averages = analyses.map((a) => a.average).toList(growable: false);
    final passCount = analyses.where((a) => a.average >= passingLine).length;
    final excellentCount = analyses.where((a) => a.average >= 90).length;
    return ClassStats(
      total: analyses.length,
      average: mean(averages),
      median: median(averages),
      stdDev: stdDev(averages),
      highest: averages.reduce(math.max),
      lowest: averages.reduce(math.min),
      passCount: passCount,
      excellentCount: excellentCount,
      passRate: passCount / analyses.length * 100,
      excellentRate: excellentCount / analyses.length * 100,
      distribution: distribution(averages, passingLine: passingLine),
    );
  }

  /// 单门课程统计。
  static List<CourseStat> courseStats(
    List<StudentAnalysis> analyses,
    List<Course> courses,
    double passingLine,
  ) {
    final result = <CourseStat>[];
    for (final course in courses) {
      final values = analyses
          .map((a) => a.currentScores[course.id])
          .whereType<double>()
          .toList(growable: false);
      if (values.isEmpty) continue;
      result.add(
        CourseStat(
          course: course,
          average: mean(values),
          highest: values.reduce(math.max),
          lowest: values.reduce(math.min),
          stdDev: stdDev(values),
          passRate:
              values.where((v) => v >= passingLine).length /
              values.length *
              100,
          count: values.length,
        ),
      );
    }
    return result;
  }

  /// 班级历次考试平均分（用于折线图），只包含当前考试（含）之前的场次。
  ///
  /// 关键口径：
  /// - 绝不把“晚于当前考试”的场次补 0，否则切到早期考试会出现断崖式假数据；
  /// - 某场考试没有任何有效成绩时直接跳过，而不是写入 0 分；
  /// - 返回考试实体与均分的配对，保证图表横轴标签与数值严格对应。
  static List<({Exam exam, double average})> classExamHistory(
    List<StudentAnalysis> analyses,
    List<Exam> exams, {
    int? currentExamId,
  }) {
    final sorted = [...exams]..sort((a, b) => a.seq.compareTo(b.seq));
    if (sorted.isEmpty) return const [];
    final target = currentExamId == null
        ? sorted.last
        : sorted.firstWhere(
            (e) => e.id == currentExamId,
            orElse: () => sorted.last,
          );
    final result = <({Exam exam, double average})>[];
    for (final exam in sorted) {
      if (exam.seq > target.seq) break;
      final values = analyses
          .map((a) => a.examAverages[exam.id])
          .whereType<double>()
          .toList(growable: false);
      if (values.isEmpty) continue;
      result.add((exam: exam, average: mean(values)));
    }
    return List<({Exam exam, double average})>.unmodifiable(result);
  }

  /// 班级历次考试平均分（兼容只关心数值的调用方）。
  static List<double> classExamAverages(
    List<StudentAnalysis> analyses,
    List<Exam> exams, {
    int? currentExamId,
  }) {
    return classExamHistory(
      analyses,
      exams,
      currentExamId: currentExamId,
    ).map((item) => item.average).toList(growable: false);
  }

  /// 预警汇总。
  static RiskSummary riskSummary(List<StudentAnalysis> analyses) {
    var high = 0;
    var middle = 0;
    var low = 0;
    for (final a in analyses) {
      switch (a.risk.level) {
        case 2:
          high++;
          break;
        case 1:
          middle++;
          break;
        default:
          low++;
          break;
      }
    }
    return RiskSummary(high: high, middle: middle, low: low);
  }
}

class _StudentDraft {
  _StudentDraft({
    required this.student,
    required this.examAverages,
    required this.currentScores,
    required this.average,
    required this.weightedAverage,
    required this.grade,
    required this.passed,
    required this.minScore,
    required this.minCourse,
    required this.failCount,
  });

  final Student student;
  final Map<int, double> examAverages;
  final Map<int, double> currentScores;
  final double average;
  final double weightedAverage;
  final String grade;
  final bool passed;
  final double minScore;
  final String minCourse;
  final int failCount;
}
