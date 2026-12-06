import 'package:flutter_test/flutter_test.dart';
import 'package:student_score_app/core/validators.dart';

void main() {
  group('姓名校验', () {
    test('空值与空白被拒绝', () {
      expect(Validators.name(null), '请输入姓名');
      expect(Validators.name('   '), '请输入姓名');
    });

    test('少于 2 个字符被拒绝', () {
      expect(Validators.name('张'), '姓名至少 2 个字符');
    });

    test('2～20 个字符通过', () {
      expect(Validators.name('张三'), isNull);
      expect(Validators.name('欧阳娜娜'), isNull);
      expect(Validators.name('一' * 20), isNull);
    });

    test('超过 20 个字符被拒绝', () {
      expect(Validators.name('一' * 21), '姓名不能超过 20 个字符');
    });
  });

  group('学号校验', () {
    test('空值与过短被拒绝', () {
      expect(Validators.studentNo(''), '请输入学号');
      expect(Validators.studentNo('12345'), '学号至少 6 位');
    });

    test('含非法字符被拒绝', () {
      expect(Validators.studentNo('2023-01'), '学号只能包含数字和字母');
      expect(Validators.studentNo('2023 01'), '学号只能包含数字和字母');
    });

    test('正常学号通过', () {
      expect(Validators.studentNo('20230309430208'), isNull);
      expect(Validators.studentNo('S2023A1'), isNull);
    });
  });

  group('年龄校验', () {
    test('非数字与空值被拒绝', () {
      expect(Validators.age(''), '请输入年龄');
      expect(Validators.age('二十'), '请输入年龄');
    });

    test('小于 15 或大于 60 被拒绝', () {
      expect(Validators.age('14'), '年龄需在 15～60 之间');
      expect(Validators.age('61'), '年龄需在 15～60 之间');
    });

    test('边界 15 与 60 通过', () {
      expect(Validators.age('15'), isNull);
      expect(Validators.age('60'), isNull);
    });
  });

  group('成绩校验', () {
    test('空值提示带课程名', () {
      expect(Validators.score('', courseName: '高等数学'), '请输入高等数学成绩');
      expect(Validators.score(null), '请输入成绩');
    });

    test('非数字被拒绝', () {
      expect(Validators.score('abc'), '请输入数字');
      expect(Validators.score('九十分'), '请输入数字');
    });

    test('0 分与 100 分合法', () {
      expect(Validators.score('0'), isNull);
      expect(Validators.score('100'), isNull);
      expect(Validators.score('88.5'), isNull);
    });

    test('越界成绩被拒绝', () {
      expect(Validators.score('-1'), '应在 0～100 之间');
      expect(Validators.score('100.1'), '应在 0～100 之间');
    });

    test('parseScore 与校验规则保持一致', () {
      expect(Validators.parseScore('0'), 0);
      expect(Validators.parseScore('59.9'), closeTo(59.9, 1e-9));
      expect(Validators.parseScore('101'), isNull);
      expect(Validators.parseScore('abc'), isNull);
      expect(Validators.parseScore(''), isNull);
    });
  });

  test('班级校验', () {
    expect(Validators.className(''), '请输入班级');
    expect(Validators.className('23人工智能2班'), isNull);
  });
}
