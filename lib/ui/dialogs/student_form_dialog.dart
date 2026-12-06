import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/validators.dart';
import '../../core/app_theme.dart';
import '../../models/analysis.dart';
import '../../models/entities.dart';
import '../../providers/student_provider.dart';
import '../../services/analytics_service.dart';
import '../responsive.dart';
import '../widgets/common.dart';

/// 新增 / 编辑学生表单。
///
/// - 新增：录入基本信息与本次考试的各科成绩；
/// - 编辑：预填原有数据，保存时同步更新数据库与内存状态；
/// - 输入过程中实时预览平均分、等级与学分加权平均分。
///
/// 宽屏为居中对话框，窄屏（Android）自动切换为全屏对话框，
/// 正文可滚动、键盘弹起时自动让位，表单字段改为单列排布。
class StudentFormDialog extends StatefulWidget {
  const StudentFormDialog({
    super.key,
    this.initial,
    this.autoValidate = false,
    this.prefillStudent,
    this.prefillScores,
  });

  /// 编辑模式下的原始记录。
  final StudentAnalysis? initial;

  /// 打开后立即触发校验（用于演示校验提示）。
  final bool autoValidate;

  /// 仅用于演示 / 复制的预填数据。
  final Student? prefillStudent;
  final Map<int, double>? prefillScores;

  @override
  State<StudentFormDialog> createState() => _StudentFormDialogState();
}

class _StudentFormDialogState extends State<StudentFormDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _noCtrl = TextEditingController();
  final _ageCtrl = TextEditingController();
  final _classCtrl = TextEditingController();
  final Map<int, TextEditingController> _scoreCtrls = {};

  bool _saving = false;
  String? _errorText;

  bool get _isEdit => widget.initial != null;

  @override
  void initState() {
    super.initState();
    final provider = context.read<StudentProvider>();
    final source = widget.initial?.student ?? widget.prefillStudent;
    _nameCtrl.text = source?.name ?? '';
    _noCtrl.text = source?.studentNo ?? '';
    _ageCtrl.text = source == null ? '' : '${source.age}';
    _classCtrl.text = source?.className ?? provider.selectedClassName;
    final scoreSource = widget.initial?.currentScores ?? widget.prefillScores;
    for (final course in provider.courses) {
      final value = scoreSource?[course.id];
      final ctrl = TextEditingController(
        text: value == null ? '' : value.toStringAsFixed(1),
      );
      ctrl.addListener(_onChanged);
      _scoreCtrls[course.id] = ctrl;
    }
    _nameCtrl.addListener(_onChanged);
    _noCtrl.addListener(_onChanged);
    _ageCtrl.addListener(_onChanged);
    if (widget.autoValidate) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _formKey.currentState?.validate();
      });
    }
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _noCtrl.dispose();
    _ageCtrl.dispose();
    _classCtrl.dispose();
    for (final ctrl in _scoreCtrls.values) {
      ctrl.dispose();
    }
    super.dispose();
  }

  Map<int, double> _currentScores() {
    final result = <int, double>{};
    _scoreCtrls.forEach((courseId, ctrl) {
      final value = double.tryParse(ctrl.text.trim());
      if (value != null) result[courseId] = value;
    });
    return result;
  }

  Future<void> _save() async {
    final provider = context.read<StudentProvider>();
    setState(() => _errorText = null);
    if (!(_formKey.currentState?.validate() ?? false)) {
      setState(() => _errorText = '请检查标红的输入项后再保存');
      return;
    }
    setState(() => _saving = true);
    try {
      final age = int.parse(_ageCtrl.text.trim());
      final student = Student(
        id: widget.initial?.student.id,
        studentNo: _noCtrl.text.trim(),
        name: _nameCtrl.text.trim(),
        age: age,
        className: _classCtrl.text.trim(),
        createdAt: widget.initial?.student.createdAt ?? _now(),
      );
      final scores = _currentScores();
      if (scores.length != provider.courses.length) {
        throw const AppException('请完整填写所有课程成绩');
      }
      if (_isEdit) {
        await provider.updateStudent(student: student, scores: scores);
      } else {
        await provider.addStudent(student: student, scores: scores);
      }
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      final savedName = student.name;
      Navigator.of(context).pop(true);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            _isEdit
                ? '已保存 $savedName 的成绩修改'
                : '已添加学生 $savedName（${student.studentNo}）',
          ),
          duration: const Duration(seconds: 2),
        ),
      );
    } on AppException catch (e) {
      setState(() {
        _errorText = e.message;
        _saving = false;
      });
    } catch (e) {
      setState(() {
        _errorText = '保存失败：$e';
        _saving = false;
      });
    }
  }

  String _now() {
    final t = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${t.year}-${two(t.month)}-${two(t.day)} ${two(t.hour)}:${two(t.minute)}:${two(t.second)}';
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<StudentProvider>();
    final courses = provider.courses;
    final examName = provider.currentExam?.name ?? '当前考试';
    final size = MediaQuery.sizeOf(context);
    final dialogWidth = (size.width * 0.72).clamp(560.0, 780.0);
    final dialogHeight = (size.height * 0.86).clamp(520.0, 760.0);

    return AppDialogFrame(
      // 保存过程中禁止返回键关闭弹窗，避免出现“已写入但不刷新”的中间态
      canPop: !_saving,
      wideWidth: dialogWidth,
      wideHeight: dialogHeight,
      header: _buildHeader(context),
      body: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SectionHeader(
              title: '基本信息',
              subtitle: '学号在系统内唯一，保存时会自动校验重复',
              icon: Icons.badge_outlined,
            ),
            const SizedBox(height: 14),
            _buildBasicFields(context),
            const SizedBox(height: 22),
            SectionHeader(
              title: '各科成绩（$examName）',
              subtitle: '成绩范围 0～100，允许 0 分，支持一位小数',
              icon: Icons.edit_note_rounded,
            ),
            const SizedBox(height: 14),
            _buildScoreFields(courses),
            const SizedBox(height: 20),
            _buildPreview(courses),
            if (_errorText != null) ...[
              const SizedBox(height: 14),
              _buildError(Theme.of(context).colorScheme),
            ],
          ],
        ),
      ),
      footer: _buildFooter(context),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final compact = context.isCompactLayout;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        compact ? 14 : 24,
        compact ? 14 : 20,
        compact ? 6 : 16,
        compact ? 12 : 18,
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  scheme.primary,
                  scheme.primary.withValues(alpha: 0.65),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              _isEdit ? Icons.edit_rounded : Icons.person_add_alt_1_rounded,
              color: Colors.white,
              size: 21,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _isEdit ? '编辑学生信息' : '新增学生',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  _isEdit
                      ? '修改后立即写回本地 SQLite 数据库，并同步刷新统计结果'
                      : '填写学生基本信息与本次考试各科成绩，保存后写入本地数据库',
                  style: TextStyle(
                    fontSize: 12,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: _saving ? null : () => Navigator.of(context).pop(false),
            icon: const Icon(Icons.close_rounded, size: 20),
            tooltip: '关闭',
          ),
        ],
      ),
    );
  }

  Widget _buildBasicFields(BuildContext context) {
    final provider = context.watch<StudentProvider>();
    final classes = provider.classNames;
    final name = _field(
      controller: _nameCtrl,
      label: '姓名',
      hint: '如：陈嘉怡',
      validator: _validateName,
    );
    final no = _field(
      controller: _noCtrl,
      label: '学号',
      hint: '如：20230309430301',
      keyboardType: TextInputType.text,
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'[0-9A-Za-z]')),
      ],
      validator: _validateNo,
    );
    final age = _field(
      controller: _ageCtrl,
      label: '年龄',
      hint: '15 ~ 60',
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      validator: _validateAge,
    );
    final className = _field(
      controller: _classCtrl,
      label: '班级',
      hint: provider.selectedClassName,
      validator: Validators.className,
      suffix: PopupMenuButton<String>(
        tooltip: '从已有班级中选择',
        icon: const Icon(Icons.expand_more_rounded, size: 18),
        onSelected: (value) {
          _classCtrl.text = value;
          setState(() {});
        },
        itemBuilder: (context) => [
          for (final item in classes)
            PopupMenuItem<String>(
              value: item,
              child: Text(item, style: const TextStyle(fontSize: 12)),
            ),
        ],
      ),
    );

    // 窄屏单列排布，宽屏两列；单列时每个输入框都有完整宽度，键盘弹起也不拥挤
    if (context.isCompactLayout) {
      return Column(
        children: [
          name,
          const SizedBox(height: 12),
          no,
          const SizedBox(height: 12),
          age,
          const SizedBox(height: 12),
          className,
        ],
      );
    }
    return Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: name),
            const SizedBox(width: 14),
            Expanded(child: no),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: age),
            const SizedBox(width: 14),
            Expanded(child: className),
          ],
        ),
      ],
    );
  }

  Widget _field({
    required TextEditingController controller,
    required String label,
    String? hint,
    TextInputType? keyboardType,
    List<TextInputFormatter>? inputFormatters,
    String? Function(String?)? validator,
    Widget? suffix,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      validator: validator,
      style: const TextStyle(fontSize: 13.5),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        suffixIcon: suffix,
        suffixIconConstraints: const BoxConstraints(minWidth: 34),
      ),
    );
  }

  Widget _buildScoreFields(List<Course> courses) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth > 620
            ? 3
            : constraints.maxWidth > 320
            ? 2
            : 1;
        const spacing = 14.0;
        final width =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;
        return Wrap(
          spacing: spacing,
          runSpacing: 14,
          children: [
            for (final course in courses)
              SizedBox(
                width: width,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextFormField(
                      controller: _scoreCtrls[course.id],
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                      ],
                      validator: (v) => _validateScore(v, course.name),
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                      decoration: InputDecoration(
                        labelText: course.name,
                        hintText: '0 ~ 100',
                        helperText: '学分 ${course.credit.toStringAsFixed(1)}',
                        helperStyle: TextStyle(
                          fontSize: 10.5,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildPreview(List<Course> courses) {
    final scheme = Theme.of(context).colorScheme;
    final scores = _currentScores();
    final complete = scores.length == courses.length;
    final average = complete ? AnalyticsService.mean(scores.values) : 0.0;
    final passingLine = context.watch<StudentProvider>().passingLine;
    final grade = AnalyticsService.gradeOf(average, passingLine);
    final weighted = complete
        ? AnalyticsService.weightedAverage({
            for (final c in courses)
              if (scores.containsKey(c.id)) c: scores[c.id]!,
          })
        : 0.0;
    final gradeColor = AppTheme.gradeColor(grade);
    final compact = context.isCompactLayout;
    return Container(
      padding: EdgeInsets.all(compact ? 13 : 16),
      decoration: BoxDecoration(
        color: scheme.primary.withValues(alpha: 0.045),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.primary.withValues(alpha: 0.16)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.auto_graph_rounded, size: 22, color: scheme.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '实时预览',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: scheme.primary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      complete
                          ? '已录入 ${scores.length} 门课程成绩，保存后自动参与统计与预警计算'
                          : '请填写全部 ${courses.length} 门课程成绩',
                      style: TextStyle(
                        fontSize: 11,
                        color: scheme.onSurfaceVariant,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _previewItem(
                  '平均分',
                  complete ? average.toStringAsFixed(2) : '--',
                  scheme.onSurface,
                ),
              ),
              Expanded(
                child: _previewItem(
                  '加权',
                  complete ? weighted.toStringAsFixed(2) : '--',
                  scheme.onSurface,
                ),
              ),
              SizedBox(
                width: 66,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '等级',
                      style: TextStyle(
                        fontSize: 11,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 4),
                    complete
                        ? GradeBadge(grade: grade, size: 26)
                        : Text(
                            '--',
                            style: TextStyle(
                              fontSize: 18,
                              color: gradeColor.withValues(alpha: 0.4),
                            ),
                          ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _previewItem(String label, String value, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
      ],
    );
  }

  Widget _buildError(ColorScheme scheme) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: scheme.error.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: scheme.error.withValues(alpha: 0.30)),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline_rounded, size: 17, color: scheme.error),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _errorText!,
              style: TextStyle(fontSize: 12, color: scheme.error),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFooter(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final compact = context.isCompactLayout;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        compact ? 14 : 24,
        10,
        compact ? 14 : 24,
        12,
      ),
      child: Row(
        children: [
          // 窄屏隐藏说明文案，把宽度留给“保存”按钮
          if (!compact) ...[
            Icon(
              Icons.shield_outlined,
              size: 15,
              color: scheme.onSurfaceVariant,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                '数据仅保存在本机 SQLite 数据库',
                style: TextStyle(
                  fontSize: 11.5,
                  color: scheme.onSurfaceVariant,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ] else
            const Spacer(),
          TextButton(
            onPressed: _saving ? null : () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          const SizedBox(width: 8),
          FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: _saving
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.check_rounded, size: 17),
            label: Text(_saving ? '保存中…' : '保存'),
          ),
        ],
      ),
    );
  }

  String? _validateName(String? value) => Validators.name(value);

  String? _validateNo(String? value) => Validators.studentNo(value);

  String? _validateAge(String? value) => Validators.age(value);

  String? _validateScore(String? value, String courseName) =>
      Validators.score(value, courseName: courseName);
}

/// 打开新增 / 编辑表单，返回是否保存成功。
Future<bool> showStudentForm(
  BuildContext context, {
  StudentAnalysis? initial,
  bool autoValidate = false,
  Student? prefillStudent,
  Map<int, double>? prefillScores,
}) async {
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => StudentFormDialog(
      initial: initial,
      autoValidate: autoValidate,
      prefillStudent: prefillStudent,
      prefillScores: prefillScores,
    ),
  );
  return result ?? false;
}
