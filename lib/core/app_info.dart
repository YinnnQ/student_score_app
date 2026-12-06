import 'package:flutter/material.dart';

/// 全局常量与项目元信息。
class AppInfo {
  static const String appName = '学生成绩管理系统';
  static const String appNameEn = 'Student Score Management System';

  /// 语义化版本号（关于页、设置页展示，并与 pubspec 保持一致）。
  static const String version = '4.5.2';

  /// 与 pubspec 中的版本号一致，展示在侧边栏与关于页。
  static const String versionShort = '4.5.2';

  /// 构建号。
  static const String build = '17';
  static const String developer = '尹俊谦';
  static const String studentNo = '20230309430208';

  /// 默认 / 演示班级；首次启动或旧数据没有班级时使用。界面实际显示的是
  /// `StudentProvider.selectedClassName`，可在顶栏随时切换。
  static const String className = '23人工智能2班';
  static const String college = '人工智能学院';
  static const String course = '嵌入式技术与智能终端课程设计';
  static const String teacher = '谢铭浪';

  /// 当前学期（成绩单等打印材料使用）。
  static const String semester = '2026—2027 学年第一学期';

  /// 默认及格线，可在“设置”中修改（答辩演示：60 → 65）。
  static const double defaultPassingLine = 60.0;

  /// 等级区间配置，仅用于界面展示。
  static const List<({String grade, String range, Color color})> gradeLegend = [
    (grade: 'A', range: '≥ 90', color: Color(0xFF12A576)),
    (grade: 'B', range: '80 ~ 89', color: Color(0xFF2F6FED)),
    (grade: 'C', range: '70 ~ 79', color: Color(0xFF7C5CE5)),
    (grade: 'D', range: '及格线 ~ 69', color: Color(0xFFE5A12E)),
    (grade: 'F', range: '< 及格线', color: Color(0xFFD1435B)),
  ];
}

/// 课程名称、学分等业务常量。
class CourseCatalog {
  static const List<String> names = [
    '高等数学',
    '大学英语',
    '程序设计基础',
    '数据结构',
    '人工智能导论',
  ];
}

/// 数据版本：数据库结构变更时递增。
class DbConfig {
  static const String fileName = 'student_score.db';
  static const int version = 3;
}
