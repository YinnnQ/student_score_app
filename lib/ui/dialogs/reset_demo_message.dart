import '../../data/seed_data.dart';

/// 重置演示数据确认框的第一句说明。
///
/// 数字直接取自 [seed_data.dart] 里的种子常量，不再手写，
/// 避免「确认框写 3 个班级、实际重置成 9 个班级」这类文案与数据脱节的问题。
///
/// 例如当前种子为 9 个班级 / 432 名学生 / 8 门课程 / 3 次考试时返回：
/// `将清空当前数据并重新写入 9 个班级、432 名学生、8 门课程、3 次考试的演示数据。`
String resetDemoIntro() {
  final classes = kSeedClasses.length;
  final students = kSeedStudents.length;
  final courses = kSeedCourses.length;
  final exams = kSeedExams.length;
  return '将清空当前数据并重新写入 $classes 个班级、$students 名学生、'
      '$courses 门课程、$exams 次考试的演示数据。';
}
