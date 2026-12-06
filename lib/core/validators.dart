/// 表单校验与成绩解析的纯函数集合。
///
/// 把校验规则从弹窗组件中抽出来，既避免界面与规则耦合，
/// 也让"姓名 2～20 字、年龄 15～60、成绩 0～100"这些约束可以被单元测试直接覆盖。
class Validators {
  Validators._();

  /// 姓名：必填，2～20 个字符。
  static String? name(String? value) {
    final v = (value ?? '').trim();
    if (v.isEmpty) return '请输入姓名';
    if (v.length < 2) return '姓名至少 2 个字符';
    if (v.length > 20) return '姓名不能超过 20 个字符';
    return null;
  }

  /// 学号：必填，6～20 位，只允许数字与字母。
  static String? studentNo(String? value) {
    final v = (value ?? '').trim();
    if (v.isEmpty) return '请输入学号';
    if (v.length < 6) return '学号至少 6 位';
    if (v.length > 20) return '学号不能超过 20 位';
    if (!RegExp(r'^[0-9A-Za-z]+$').hasMatch(v)) return '学号只能包含数字和字母';
    return null;
  }

  /// 年龄：必填，整数，15～60。
  static String? age(String? value) {
    final v = int.tryParse((value ?? '').trim());
    if (v == null) return '请输入年龄';
    if (v < 15 || v > 60) return '年龄需在 15～60 之间';
    return null;
  }

  /// 班级：必填。
  static String? className(String? value) {
    final v = (value ?? '').trim();
    if (v.isEmpty) return '请输入班级';
    if (v.length > 30) return '班级名称不能超过 30 个字符';
    return null;
  }

  /// 成绩：必填，0～100 的数值，允许 0 分与一位小数。
  static String? score(String? value, {String? courseName}) {
    final text = (value ?? '').trim();
    final label = (courseName == null || courseName.isEmpty)
        ? '成绩'
        : '$courseName成绩';
    if (text.isEmpty) return '请输入$label';
    final v = double.tryParse(text);
    if (v == null) return '请输入数字';
    if (v.isNaN || v.isInfinite) return '请输入有效数字';
    if (v < 0 || v > 100) return '应在 0～100 之间';
    return null;
  }

  /// 解析成绩文本，非法时返回 null。
  static double? parseScore(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return null;
    final v = double.tryParse(text);
    if (v == null || v.isNaN || v.isInfinite) return null;
    if (v < 0 || v > 100) return null;
    return v;
  }
}
