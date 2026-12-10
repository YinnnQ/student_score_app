import 'package:flutter_test/flutter_test.dart';
import 'package:student_score_app/data/seed_data.dart';
import 'package:student_score_app/ui/dialogs/reset_demo_message.dart';

void main() {
  group('resetDemoIntro', () {
    test('数字来自种子常量，与真实演示数据一致', () {
      final message = resetDemoIntro();
      expect(message, contains('${kSeedClasses.length} 个班级'));
      expect(message, contains('${kSeedStudents.length} 名学生'));
      expect(message, contains('${kSeedCourses.length} 门课程'));
      expect(message, contains('${kSeedExams.length} 次考试'));
    });

    test('当前种子为 9 班 / 432 人 / 8 课 / 3 考', () {
      expect(kSeedClasses.length, 9);
      expect(kSeedStudents.length, 432);
      expect(kSeedCourses.length, 8);
      expect(kSeedExams.length, 3);
      expect(resetDemoIntro(), '将清空当前数据并重新写入 9 个班级、432 名学生、8 门课程、3 次考试的演示数据。');
    });

    test('不再残留旧演示数据的 3 班 / 28 人文案', () {
      final message = resetDemoIntro();
      expect(message.contains('3 个班级'), isFalse);
      expect(message.contains('28 名学生'), isFalse);
      expect(message.contains('5 门课程'), isFalse);
    });
  });
}
