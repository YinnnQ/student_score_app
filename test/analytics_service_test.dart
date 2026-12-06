import 'package:flutter_test/flutter_test.dart';
import 'package:student_score_app/models/entities.dart';
import 'package:student_score_app/services/analytics_service.dart';

void main() {
  group('基础统计', () {
    test('算术平均分与空集合处理', () {
      expect(AnalyticsService.mean([85, 92, 78, 88]), closeTo(85.75, 1e-9));
      expect(AnalyticsService.mean(const <double>[]), 0);
    });

    test('中位数（奇数与偶数个）', () {
      expect(AnalyticsService.median([70, 80, 90]), 80);
      expect(AnalyticsService.median([70, 80, 90, 100]), 85);
    });

    test('总体标准差', () {
      expect(
        AnalyticsService.stdDev([2, 4, 4, 4, 5, 5, 7, 9]),
        closeTo(2.0, 1e-9),
      );
    });

    test('分数段分布', () {
      final dist = AnalyticsService.distribution([
        50,
        59.9,
        60,
        65,
        70,
        79.9,
        80,
        89.9,
        90,
        100,
      ]);
      expect(dist['<60'], 2);
      expect(dist['60-69'], 2);
      expect(dist['70-79'], 2);
      expect(dist['80-89'], 2);
      expect(dist['90-100'], 2);
    });
  });

  group('等级评定边界', () {
    test('及格线 60：59.9 为 F，60 为 D', () {
      expect(AnalyticsService.gradeOf(59.9, 60), 'F');
      expect(AnalyticsService.gradeOf(60, 60), 'D');
      expect(AnalyticsService.isPassing(59.9, 60), isFalse);
      expect(AnalyticsService.isPassing(60, 60), isTrue);
    });

    test('及格线 65：64.9 为 F，65 为 D', () {
      expect(AnalyticsService.gradeOf(64.9, 65), 'F');
      expect(AnalyticsService.gradeOf(65, 65), 'D');
    });

    test('A/B/C 等级边界', () {
      expect(AnalyticsService.gradeOf(90, 60), 'A');
      expect(AnalyticsService.gradeOf(89.99, 60), 'B');
      expect(AnalyticsService.gradeOf(80, 60), 'B');
      expect(AnalyticsService.gradeOf(79.99, 60), 'C');
      expect(AnalyticsService.gradeOf(70, 60), 'C');
      expect(AnalyticsService.gradeOf(69.99, 60), 'D');
    });

    test('学分加权平均分', () {
      const math = Course(id: 1, name: '高等数学', credit: 4);
      const english = Course(id: 2, name: '大学英语', credit: 2);
      final result = AnalyticsService.weightedAverage({math: 80, english: 95});
      expect(result, closeTo(85.0, 1e-9));
    });
  });

  group('趋势预测（一元线性回归）', () {
    test('匀速上升的三次成绩', () {
      final trend = AnalyticsService.trendOf([80, 85, 90]);
      expect(trend.slope, closeTo(5, 1e-9));
      expect(trend.predicted, closeTo(95, 1e-9));
      expect(trend.r2, closeTo(1, 1e-9));
      expect(trend.label, '稳步上升');
      expect(trend.direction, 1);
    });

    test('匀速下降的三次成绩', () {
      final trend = AnalyticsService.trendOf([90, 80, 70]);
      expect(trend.slope, closeTo(-10, 1e-9));
      expect(trend.predicted, closeTo(60, 1e-9));
      expect(trend.label, '明显下滑');
      expect(trend.direction, -1);
    });

    test('持平成绩的斜率接近 0', () {
      final trend = AnalyticsService.trendOf([78, 78, 78]);
      expect(trend.slope, closeTo(0, 1e-9));
      expect(trend.direction, 0);
    });

    test('仅有两次成绩时仍可拟合', () {
      final trend = AnalyticsService.trendOf([70, 80]);
      expect(trend.slope, closeTo(10, 1e-9));
      expect(trend.predicted, closeTo(90, 1e-9));
    });

    test('空历史数据返回安全值', () {
      final trend = AnalyticsService.trendOf(const <double>[]);
      expect(trend.history, isEmpty);
      expect(trend.predicted, 0);
      expect(trend.label, '数据不足');
    });
  });

  group('学业预警（四因子加权）', () {
    test('高风险：低分、下滑、预测不及格', () {
      final risk = AnalyticsService.riskOf(
        average: 52,
        predicted: 48,
        slope: -6,
        minScore: 38,
        failCount: 4,
        history: const [62, 57, 52],
        passingLine: 60,
        totalCourses: 5,
        trendDirection: -1,
      );
      expect(risk.level, 2);
      expect(risk.score, greaterThanOrEqualTo(70));
      expect(risk.factors, hasLength(4));
      expect(risk.reasons, isNotEmpty);
      expect(risk.suggestions, isNotEmpty);
    });

    test('低风险：稳定且高于及格线', () {
      final risk = AnalyticsService.riskOf(
        average: 88,
        predicted: 89,
        slope: 1.2,
        minScore: 82,
        failCount: 0,
        history: const [86, 87, 88],
        passingLine: 60,
        totalCourses: 5,
        trendDirection: 1,
      );
      expect(risk.level, 0);
      expect(risk.score, lessThan(30));
    });

    test('风险分不超过 100', () {
      final risk = AnalyticsService.riskOf(
        average: 30,
        predicted: 20,
        slope: -12,
        minScore: 20,
        failCount: 5,
        history: const [70, 50, 30],
        passingLine: 60,
        totalCourses: 5,
        trendDirection: -1,
      );
      expect(risk.score, lessThanOrEqualTo(100));
    });
  });

  group('短板诊断（标准分）', () {
    test('低于班级均值且标准分较低的课程被识别', () {
      const math = Course(id: 1, name: '高等数学', credit: 4);
      const english = Course(id: 2, name: '大学英语', credit: 2);
      final weaknesses = AnalyticsService.weaknessesOf(
        courseScores: const {math: 55, english: 88},
        courseStats: const {
          1: (mean: 75.0, std: 10.0),
          2: (mean: 85.0, std: 8.0),
        },
      );
      expect(weaknesses, hasLength(1));
      expect(weaknesses.first.course.name, '高等数学');
      expect(weaknesses.first.zScore, closeTo(-2.0, 1e-9));
      expect(weaknesses.first.suggestion, isNotEmpty);
    });

    test('没有明显短板时返回空列表', () {
      const math = Course(id: 1, name: '高等数学', credit: 4);
      final weaknesses = AnalyticsService.weaknessesOf(
        courseScores: const {math: 80},
        courseStats: const {1: (mean: 78.0, std: 9.0)},
      );
      expect(weaknesses, isEmpty);
    });
  });

  group('整体分析', () {
    final students = [
      const Student(
        id: 1,
        studentNo: 'A001',
        name: '甲',
        age: 20,
        className: '测试班',
      ),
      const Student(
        id: 2,
        studentNo: 'A002',
        name: '乙',
        age: 20,
        className: '测试班',
      ),
    ];
    final courses = [
      const Course(id: 1, name: '高等数学', credit: 4),
      const Course(id: 2, name: '大学英语', credit: 3),
    ];
    final exams = [
      const Exam(id: 1, name: '第一次月考', date: '2026-09-25', seq: 1),
      const Exam(id: 2, name: '期末考试', date: '2026-11-27', seq: 2),
    ];
    final scores = {
      1: {
        1: {1: 90.0, 2: 92.0},
        2: {1: 94.0, 2: 96.0},
      },
      2: {
        1: {1: 50.0, 2: 58.0},
        2: {1: 45.0, 2: 55.0},
      },
    };

    test('排名、等级与及格状态', () {
      final result = AnalyticsService.analyze(
        students: students,
        courses: courses,
        exams: exams,
        scores: scores,
        passingLine: 60,
      );
      expect(result, hasLength(2));
      expect(result.first.student.name, '甲');
      expect(result.first.rank, 1);
      expect(result.first.grade, 'A');
      expect(result.last.passed, isFalse);
      expect(result.last.failCount, 2);
    });

    test('班级统计与及格率', () {
      final result = AnalyticsService.analyze(
        students: students,
        courses: courses,
        exams: exams,
        scores: scores,
        passingLine: 60,
      );
      final stats = AnalyticsService.classStats(result, 60);
      expect(stats.total, 2);
      expect(stats.average, closeTo((95 + 50) / 2, 1e-9));
      expect(stats.passRate, closeTo(50, 1e-9));
      expect(stats.excellentRate, closeTo(50, 1e-9));
    });

    test('切换考试场次后按所选考试计算', () {
      final first = AnalyticsService.analyze(
        students: students,
        courses: courses,
        exams: exams,
        scores: scores,
        passingLine: 60,
        currentExamId: 1,
      );
      expect(first.first.average, closeTo(91, 1e-9));
      expect(first.first.trend.history, hasLength(1));
    });

    test('及格线改为 65 后等级与统计同步变化', () {
      final result = AnalyticsService.analyze(
        students: students,
        courses: courses,
        exams: exams,
        scores: scores,
        passingLine: 65,
      );
      expect(result.last.grade, 'F');
      final stats = AnalyticsService.classStats(result, 65);
      expect(stats.passRate, closeTo(50, 1e-9));
    });
  });

  group('补充统计与边界', () {
    test('单个数值的平均分与中位数', () {
      expect(AnalyticsService.mean([77.7]), closeTo(77.7, 1e-9));
      expect(AnalyticsService.median([77.7]), closeTo(77.7, 1e-9));
    });

    test('全部相同的数值标准差为 0', () {
      expect(AnalyticsService.stdDev([80, 80, 80]), 0);
    });

    test('保留两位小数的四舍五入', () {
      expect(AnalyticsService.round2(77.789), closeTo(77.79, 1e-9));
      expect(AnalyticsService.round2(59.994), closeTo(59.99, 1e-9));
    });

    test('及格线为 50 时 D/F 分界随之下移', () {
      expect(AnalyticsService.gradeOf(49.9, 50), 'F');
      expect(AnalyticsService.gradeOf(50, 50), 'D');
      expect(AnalyticsService.gradeOf(69.9, 50), 'D');
      expect(AnalyticsService.gradeOf(70, 50), 'C');
    });

    test('89.99 不应被判为 A', () {
      expect(AnalyticsService.gradeOf(89.99, 60), 'B');
      expect(AnalyticsService.gradeOf(90, 60), 'A');
    });

    test('单门课程的加权平均等于该课成绩', () {
      const course = Course(id: 1, name: '数据结构', credit: 3);
      expect(AnalyticsService.weightedAverage({course: 88}), closeTo(88, 1e-9));
    });

    test('学分为 0 时加权平均返回 0，避免除零', () {
      const course = Course(id: 1, name: '选修', credit: 0);
      expect(AnalyticsService.weightedAverage({course: 90}), 0);
    });

    test('分数段人数之和等于总人数', () {
      final dist = AnalyticsService.distribution([55, 65, 72, 78, 85, 91, 96]);
      expect(dist.values.reduce((a, b) => a + b), 7);
    });
  });

  group('趋势预测补充', () {
    test('只有一次考试时斜率归零且预测值等于该次成绩', () {
      final trend = AnalyticsService.trendOf([80]);
      expect(trend.slope, closeTo(0, 1e-9));
      expect(trend.predicted, closeTo(80, 1e-9));
      expect(trend.r2, closeTo(1, 1e-9));
      expect(trend.direction, 0);
    });

    test('波动数据拟合优度较低', () {
      final trend = AnalyticsService.trendOf([70, 90, 75]);
      expect(trend.slope, closeTo(2.5, 1e-9));
      expect(trend.predicted, closeTo(83.33, 0.01));
      expect(trend.r2, lessThan(0.2));
    });

    test('两次考试下降时预测继续下降', () {
      final trend = AnalyticsService.trendOf([90, 75]);
      expect(trend.slope, closeTo(-15, 1e-9));
      expect(trend.predicted, closeTo(60, 1e-9));
      expect(trend.direction, -1);
    });

    test('趋势历史数据被保留且顺序不变', () {
      final trend = AnalyticsService.trendOf([78, 80, 82]);
      expect(trend.history, [78, 80, 82]);
    });
  });

  group('学业预警补充', () {
    test('四因子加权：临界均分 + 平稳趋势判为中风险', () {
      final risk = AnalyticsService.riskOf(
        average: 62,
        predicted: 64,
        slope: 0,
        minScore: 68,
        failCount: 0,
        history: const [62, 62, 62],
        passingLine: 60,
        totalCourses: 5,
        trendDirection: 0,
      );
      // 均分水平 60×0.4 + 趋势 30×0.3 = 33
      expect(risk.score, closeTo(33, 1e-9));
      expect(risk.level, 1);
      expect(risk.factors, hasLength(4));
      expect(risk.suggestions, isNotEmpty);
    });

    test('均分临界但趋势向上时降为低风险', () {
      final risk = AnalyticsService.riskOf(
        average: 62,
        predicted: 70,
        slope: 1,
        minScore: 68,
        failCount: 0,
        history: const [62, 62, 62],
        passingLine: 60,
        totalCourses: 5,
        trendDirection: 1,
      );
      expect(risk.score, closeTo(24, 1e-9));
      expect(risk.level, 0);
    });

    test('四因子明细的权重之和为 1', () {
      final risk = AnalyticsService.riskOf(
        average: 58,
        predicted: 60,
        slope: -1,
        minScore: 55,
        failCount: 2,
        history: const [60, 59, 58],
        passingLine: 60,
        totalCourses: 5,
        trendDirection: -1,
      );
      final weightSum = risk.factors.fold<double>(
        0,
        (sum, f) => sum + f.weight,
      );
      expect(weightSum, closeTo(1, 1e-9));
      expect(
        risk.factors.map((f) => f.name).toList(),
        containsAll(['平均分水平', '成绩趋势', '不及格占比', '最低单科']),
      );
    });

    test('不及格与低分单科会同时抬高得分', () {
      final risk = AnalyticsService.riskOf(
        average: 58,
        predicted: 60,
        slope: 0,
        minScore: 55,
        failCount: 2,
        history: const [60, 59, 58],
        passingLine: 60,
        totalCourses: 5,
        trendDirection: 0,
      );
      // 100×0.4 + 30×0.3 + 40×0.2 + 50×0.1 = 62
      expect(risk.score, closeTo(62, 1e-9));
      expect(risk.level, 1);
      expect(risk.reasons.any((r) => r.contains('低于及格线 60')), isTrue);
      expect(risk.reasons.any((r) => r.contains('2/5 门课程')), isTrue);
      expect(risk.suggestions.length, greaterThanOrEqualTo(2));
    });

    test('及格线改为 65 后因子文案同步变化', () {
      final risk = AnalyticsService.riskOf(
        average: 63,
        predicted: 68,
        slope: 1,
        minScore: 63,
        failCount: 1,
        history: const [62, 63, 63],
        passingLine: 65,
        totalCourses: 5,
        trendDirection: 1,
      );
      expect(risk.reasons.any((r) => r.contains('及格线 65')), isTrue);
      // 100×0.4 + 0 + 20×0.2 + 50×0.1 = 49
      expect(risk.score, closeTo(49, 1e-9));
      expect(risk.level, 1);
    });

    test('下降趋势与严重低分可触发高风险', () {
      final risk = AnalyticsService.riskOf(
        average: 45,
        predicted: 40,
        slope: -6,
        minScore: 35,
        failCount: 4,
        history: const [58, 51, 45],
        passingLine: 60,
        totalCourses: 5,
        trendDirection: -1,
      );
      // 100×0.4 + 100×0.3 + 80×0.2 + 100×0.1 = 96
      expect(risk.score, closeTo(96, 1e-9));
      expect(risk.level, 2);
      expect(risk.suggestions.any((s) => s.contains('下降')), isTrue);
    });

    test('课程数为 0 时不会除零', () {
      final risk = AnalyticsService.riskOf(
        average: 0,
        predicted: 0,
        slope: 0,
        minScore: 0,
        failCount: 0,
        history: const <double>[],
        passingLine: 60,
        totalCourses: 0,
        trendDirection: 0,
      );
      expect(risk.score, closeTo(59, 1e-9));
      expect(risk.factors[2].detail, '暂无课程记录');
      expect(risk.factors[3].detail, '暂无成绩记录');
    });
  });

  group('短板诊断补充', () {
    test('仅标准分低于 -0.5 也会被识别', () {
      const course = Course(id: 1, name: '大学英语', credit: 3);
      final result = AnalyticsService.weaknessesOf(
        courseScores: const {course: 78.9},
        courseStats: const {1: (mean: 80.0, std: 2.0)},
      );
      expect(result, hasLength(1));
      expect(result.first.zScore, closeTo(-0.55, 1e-9));
    });

    test('仅低于班级均值 3 分也会被识别', () {
      const course = Course(id: 1, name: '高等数学', credit: 4);
      final result = AnalyticsService.weaknessesOf(
        courseScores: const {course: 76.0},
        courseStats: const {1: (mean: 80.0, std: 50.0)},
      );
      expect(result, hasLength(1));
      expect(result.first.delta, closeTo(-4, 1e-9));
    });

    test('标准差为 0 时不会除零', () {
      const course = Course(id: 1, name: '人工智能导论', credit: 2);
      final result = AnalyticsService.weaknessesOf(
        courseScores: const {course: 70.0},
        courseStats: const {1: (mean: 80.0, std: 0.0)},
      );
      expect(result, hasLength(1));
      expect(result.first.zScore, 0);
    });

    test('最多只返回 3 门短板课程', () {
      const c1 = Course(id: 1, name: '高等数学', credit: 4);
      const c2 = Course(id: 2, name: '大学英语', credit: 3);
      const c3 = Course(id: 3, name: '程序设计基础', credit: 4);
      const c4 = Course(id: 4, name: '数据结构', credit: 3);
      final result = AnalyticsService.weaknessesOf(
        courseScores: const {c1: 60, c2: 62, c3: 58, c4: 64},
        courseStats: const {
          1: (mean: 75.0, std: 10.0),
          2: (mean: 78.0, std: 10.0),
          3: (mean: 72.0, std: 10.0),
          4: (mean: 80.0, std: 10.0),
        },
      );
      expect(result, hasLength(3));
      // 按标准分升序：c3(-1.4) < c1(-1.5)? 比较实际 z 值排序
      expect(result.first.zScore <= result.last.zScore, isTrue);
    });
  });

  group('整体分析补充', () {
    final students = [
      const Student(
        id: 1,
        studentNo: 'B001',
        name: '甲',
        age: 20,
        className: '测试班',
      ),
      const Student(
        id: 2,
        studentNo: 'B002',
        name: '乙',
        age: 20,
        className: '测试班',
      ),
      const Student(
        id: 3,
        studentNo: 'B003',
        name: '丙',
        age: 20,
        className: '测试班',
      ),
    ];
    final courses = [
      const Course(id: 1, name: '高等数学', credit: 4),
      const Course(id: 2, name: '大学英语', credit: 3),
    ];
    final exams = [
      const Exam(id: 1, name: '期中考试', date: '2026-10-30', seq: 1),
      const Exam(id: 2, name: '期末考试', date: '2026-11-27', seq: 2),
    ];

    test('同分学生名次并列且后续名次跳号', () {
      final scores = {
        1: {
          1: {1: 80.0, 2: 80.0},
          2: {1: 90.0, 2: 90.0},
        },
        2: {
          1: {1: 80.0, 2: 80.0},
          2: {1: 90.0, 2: 90.0},
        },
        3: {
          1: {1: 70.0, 2: 70.0},
          2: {1: 80.0, 2: 80.0},
        },
      };
      final result = AnalyticsService.analyze(
        students: students,
        courses: courses,
        exams: exams,
        scores: scores,
        passingLine: 60,
      );
      expect(result[0].rank, 1);
      expect(result[1].rank, 1);
      expect(result[2].rank, 3);
    });

    test('缺少当前考试记录的学生被跳过', () {
      final scores = {
        1: {
          1: {1: 80.0, 2: 80.0},
          2: {1: 90.0, 2: 90.0},
        },
        2: {
          1: {1: 70.0, 2: 70.0},
        },
      };
      final result = AnalyticsService.analyze(
        students: students,
        courses: courses,
        exams: exams,
        scores: scores,
        passingLine: 60,
      );
      expect(result, hasLength(1));
      expect(result.first.student.name, '甲');
    });

    test('课程没有成绩时不参与课程统计', () {
      final scores = {
        1: {
          2: {1: 80.0},
        },
      };
      final result = AnalyticsService.analyze(
        students: students.take(1).toList(),
        courses: courses,
        exams: exams,
        scores: scores,
        passingLine: 60,
      );
      final stats = AnalyticsService.courseStats(result, courses, 60);
      expect(stats, hasLength(1));
      expect(stats.first.course.name, '高等数学');
    });

    test('预警汇总按等级计数', () {
      final scores = {
        1: {
          2: {1: 95.0, 2: 95.0},
        },
        2: {
          2: {1: 45.0, 2: 45.0},
        },
      };
      final result = AnalyticsService.analyze(
        students: students.take(2).toList(),
        courses: courses,
        exams: exams,
        scores: scores,
        passingLine: 60,
      );
      final summary = AnalyticsService.riskSummary(result);
      expect(summary.high + summary.middle + summary.low, 2);
      expect(summary.high, greaterThanOrEqualTo(1));
    });

    test('空学生列表返回空结果', () {
      final result = AnalyticsService.analyze(
        students: const [],
        courses: courses,
        exams: exams,
        scores: const {},
        passingLine: 60,
      );
      expect(result, isEmpty);
      expect(AnalyticsService.classStats(result, 60).total, 0);
    });
  });

  group('B1 切换早期考试后的班级趋势回归', () {
    final students = [
      const Student(
        id: 1,
        studentNo: 'C001',
        name: '甲',
        age: 20,
        className: '测试班',
      ),
      const Student(
        id: 2,
        studentNo: 'C002',
        name: '乙',
        age: 20,
        className: '测试班',
      ),
    ];
    const courses = [Course(id: 1, name: '高等数学', credit: 4)];
    final exams = [
      const Exam(id: 1, name: '第一次月考', date: '2026-09-25', seq: 1),
      const Exam(id: 2, name: '期中考试', date: '2026-10-30', seq: 2),
      const Exam(id: 3, name: '期末考试', date: '2026-11-27', seq: 3),
    ];
    final scores = {
      1: {
        1: {1: 80.0},
        2: {1: 82.0},
        3: {1: 84.0},
      },
      2: {
        1: {1: 70.0},
        2: {1: 72.0},
        3: {1: 74.0},
      },
    };

    test('选第一次月考时只使用当前及以前场次，且不会补 0', () {
      final analyses = AnalyticsService.analyze(
        students: students,
        courses: courses,
        exams: exams,
        scores: scores,
        passingLine: 60,
        currentExamId: 1,
      );
      final history = AnalyticsService.classExamHistory(
        analyses,
        exams,
        currentExamId: 1,
      );
      expect(history.map((e) => e.exam.name), ['第一次月考']);
      expect(history.single.average, closeTo(75, 1e-9));
      final trend = AnalyticsService.trendOf(
        history.map((e) => e.average).toList(),
      );
      expect(trend.predicted, inInclusiveRange(0, 100));
      expect(trend.predicted, closeTo(75, 1e-9));
    });

    test('选期中考试时趋势预测为合理正数且环比不荒唐', () {
      final analyses = AnalyticsService.analyze(
        students: students,
        courses: courses,
        exams: exams,
        scores: scores,
        passingLine: 60,
        currentExamId: 2,
      );
      final averages = AnalyticsService.classExamAverages(
        analyses,
        exams,
        currentExamId: 2,
      );
      expect(averages, hasLength(2));
      expect(averages, everyElement(inInclusiveRange(0, 100)));
      final trend = AnalyticsService.trendOf(averages);
      expect(trend.predicted, inInclusiveRange(0, 100));
      final delta = averages.last - averages[averages.length - 2];
      expect(delta.abs(), lessThan(20));
    });

    test('没有任何成绩的场次会被跳过而不是写入 0', () {
      final onlyFirst = {
        1: {
          1: {1: 80.0},
        },
      };
      final analyses = AnalyticsService.analyze(
        students: students,
        courses: courses,
        exams: exams,
        scores: onlyFirst,
        passingLine: 60,
        currentExamId: 1,
      );
      final history = AnalyticsService.classExamHistory(
        analyses,
        exams,
        currentExamId: 1,
      );
      expect(history, hasLength(1));
      expect(history.single.average, 80);
    });
  });

  group('B8 分数段随及格线动态变化', () {
    test('及格线 65 时使用 <65 / 65-69 / 70-79 等区间', () {
      final bands = AnalyticsService.scoreBands(65);
      expect(bands.map((b) => b.label), [
        '<65',
        '65-69',
        '70-79',
        '80-89',
        '90-100',
      ]);
      final dist = AnalyticsService.distribution([
        64.9,
        65,
        69.9,
        70,
        89.9,
        90,
      ], passingLine: 65);
      expect(dist['<65'], 1);
      expect(dist['65-69'], 2);
      expect(dist['70-79'], 1);
      expect(dist['80-89'], 1);
      expect(dist['90-100'], 1);
      expect(dist.values.reduce((a, b) => a + b), 6);
    });

    test('及格线 70 时不再生成空的 70-69 区间', () {
      final bands = AnalyticsService.scoreBands(70);
      expect(bands.map((b) => b.label), ['<70', '70-79', '80-89', '90-100']);
      final dist = AnalyticsService.distribution([
        69.9,
        70,
        90,
      ], passingLine: 70);
      expect(dist['<70'], 1);
      expect(dist['70-79'], 1);
      expect(dist['90-100'], 1);
    });
  });

  group('预测区间', () {
    test('三点以上且存在残差时给出 0～100 内的区间', () {
      final band = AnalyticsService.predictionBand([70, 90, 75]);
      expect(band, isNotNull);
      expect(band!.low, inInclusiveRange(0, 100));
      expect(band.high, inInclusiveRange(0, 100));
      expect(band.low, lessThanOrEqualTo(band.high));
    });

    test('样本不足或完美直线时返回 null', () {
      expect(AnalyticsService.predictionBand([80, 90]), isNull);
      expect(AnalyticsService.predictionBand([80, 85, 90]), isNull);
    });
  });
}
