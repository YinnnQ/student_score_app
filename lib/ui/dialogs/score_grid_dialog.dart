import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../data/database_service.dart' show ScoreCell;
import '../../models/entities.dart';
import '../../providers/student_provider.dart';
import '../responsive.dart';
import '../widgets/common.dart';

/// 打开班级批量录入对话框。
Future<void> showScoreGridDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const ScoreGridDialog(),
  );
}

/// 班级批量录入：当前考试 × 全部学生 × 全部课程的二维网格。
///
/// 交互：
/// - Tab / Enter 下一格，Shift+Tab 上一格，方向键上下左右移动；
/// - Ctrl+V 从 Excel 粘贴多行多列（按 `\t` 与 `\n` 切分，从当前格开始填充）；
/// - 每格校验 0–100、最多 1 位小数，非法格红框 + 悬浮提示；
/// - 保存时只提交发生变化的格子，空值表示“不录入 / 删除该条”，
///   全部写入在同一个数据库事务中。
class ScoreGridDialog extends StatefulWidget {
  const ScoreGridDialog({super.key});

  @override
  State<ScoreGridDialog> createState() => _ScoreGridDialogState();
}

class _ScoreGridDialogState extends State<ScoreGridDialog> {
  late final List<Student> _students;
  late final List<Course> _courses;
  late final Map<ScoreCell, TextEditingController> _controllers;
  late final Map<ScoreCell, FocusNode> _nodes;
  final Map<ScoreCell, double?> _initial = {};

  bool _showErrors = false;
  bool _saving = false;

  /// 学生列宽与课程列最小宽度（横向滚动时保持可读）。
  static const double _studentColumnWidth = 128;
  static const double _courseColumnWidth = 96;

  @override
  void initState() {
    super.initState();
    final provider = context.read<StudentProvider>();
    _students = [...provider.students]
      ..sort((a, b) => a.studentNo.compareTo(b.studentNo));
    _courses = provider.courses;
    final existing = provider.currentExamScores;
    _controllers = {};
    _nodes = {};
    for (final student in _students) {
      final studentId = student.id;
      if (studentId == null) continue;
      for (final course in _courses) {
        final cell = (studentId: studentId, courseId: course.id);
        final value = existing[studentId]?[course.id];
        _initial[cell] = value;
        _controllers[cell] = TextEditingController(
          text: value == null ? '' : _formatScore(value),
        );
        _nodes[cell] = FocusNode(
          onKeyEvent: (node, event) => _handleKey(cell, event),
        );
      }
    }
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    for (final node in _nodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  String _formatScore(double value) {
    if (value == value.roundToDouble()) return value.toStringAsFixed(0);
    return value.toStringAsFixed(1);
  }

  ScoreCell _cellOf(Student student, Course course) =>
      (studentId: student.id!, courseId: course.id);

  // ---------------------------------------------------------------------------
  // 校验
  // ---------------------------------------------------------------------------

  /// 空字符串视为“不录入”，其余必须是 0–100 且最多 1 位小数。
  ({bool valid, String? message}) _validate(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return (valid: true, message: null);
    if (!RegExp(r'^\d{1,3}(\.\d)?$').hasMatch(trimmed)) {
      return (valid: false, message: '成绩最多保留 1 位小数（0–100）');
    }
    final parsed = double.tryParse(trimmed);
    if (parsed == null) return (valid: false, message: '请输入数字');
    if (parsed < 0 || parsed > 100) {
      return (valid: false, message: '成绩需在 0–100 之间');
    }
    return (valid: true, message: null);
  }

  bool _isInvalid(ScoreCell cell) {
    if (!_showErrors) return false;
    return !_validate(_controllers[cell]?.text ?? '').valid;
  }

  /// 返回发生变化的格子：空字符串表示删除该条成绩。
  Map<ScoreCell, double?> _changedCells() {
    final changes = <ScoreCell, double?>{};
    _controllers.forEach((cell, controller) {
      final text = controller.text.trim();
      final next = text.isEmpty ? null : double.parse(text);
      final before = _initial[cell];
      final same = next == null
          ? before == null
          : before != null && (before - next).abs() < 1e-9;
      if (!same) changes[cell] = next;
    });
    return changes;
  }

  int get _totalCells => _students.length * _courses.length;

  int get _filledCells {
    var filled = 0;
    for (final controller in _controllers.values) {
      if (controller.text.trim().isNotEmpty) filled++;
    }
    return filled;
  }

  int get _changedCount {
    var changed = 0;
    _controllers.forEach((cell, controller) {
      final text = controller.text.trim();
      final before = _initial[cell];
      if (text.isEmpty) {
        if (before != null) changed++;
        return;
      }
      final next = double.tryParse(text);
      if (next == null || before == null || (before - next).abs() >= 1e-9) {
        changed++;
      }
    });
    return changed;
  }

  // ---------------------------------------------------------------------------
  // 键盘导航与粘贴
  // ---------------------------------------------------------------------------

  int _rowOf(ScoreCell cell) =>
      _students.indexWhere((student) => student.id == cell.studentId);

  int _colOf(ScoreCell cell) =>
      _courses.indexWhere((course) => course.id == cell.courseId);

  void _focusCell(int row, int col) {
    if (row < 0 || col < 0) return;
    if (row >= _students.length || col >= _courses.length) return;
    final student = _students[row];
    final course = _courses[col];
    if (student.id == null) return;
    final node = _nodes[_cellOf(student, course)];
    if (node == null) return;
    node.requestFocus();
    final controller = _controllers[_cellOf(student, course)];
    if (controller != null) {
      controller.selection = TextSelection(
        baseOffset: 0,
        extentOffset: controller.text.length,
      );
    }
  }

  void _moveLinear(ScoreCell cell, int delta) {
    final row = _rowOf(cell);
    final col = _colOf(cell);
    if (row < 0 || col < 0) return;
    final index = row * _courses.length + col + delta;
    if (index < 0 || index >= _totalCells) return;
    _focusCell(index ~/ _courses.length, index % _courses.length);
  }

  void _moveVertical(ScoreCell cell, int delta) {
    _focusCell(_rowOf(cell) + delta, _colOf(cell));
  }

  void _moveHorizontal(ScoreCell cell, int delta) {
    _focusCell(_rowOf(cell), _colOf(cell) + delta);
  }

  KeyEventResult _handleKey(ScoreCell cell, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final keyboard = HardwareKeyboard.instance;
    final key = event.logicalKey;
    final shift = keyboard.isShiftPressed;
    if (keyboard.isControlPressed && key == LogicalKeyboardKey.keyV) {
      _pasteFromClipboard(cell);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.tab ||
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      _moveLinear(cell, shift ? -1 : 1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowRight) {
      _moveHorizontal(cell, 1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowLeft) {
      _moveHorizontal(cell, -1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowDown) {
      _moveVertical(cell, 1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowUp) {
      _moveVertical(cell, -1);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  Future<void> _pasteFromClipboard(ScoreCell start) async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text;
    if (text == null || text.trim().isEmpty) return;
    final rows = text
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .split('\n');
    if (rows.isNotEmpty && rows.last.trim().isEmpty) rows.removeLast();
    final startRow = _rowOf(start);
    final startCol = _colOf(start);
    if (startRow < 0 || startCol < 0) return;
    var written = 0;
    for (var r = 0; r < rows.length; r++) {
      final rowIndex = startRow + r;
      if (rowIndex >= _students.length) break;
      final cells = rows[r].split('\t');
      for (var c = 0; c < cells.length; c++) {
        final colIndex = startCol + c;
        if (colIndex >= _courses.length) break;
        final controller =
            _controllers[_cellOf(_students[rowIndex], _courses[colIndex])];
        if (controller == null) continue;
        controller.text = cells[c].trim();
        written++;
      }
    }
    if (!mounted) return;
    setState(() {});
    _showSnack('已从剪贴板粘贴 $written 个单元格');
  }

  // ---------------------------------------------------------------------------
  // 保存
  // ---------------------------------------------------------------------------

  Future<void> _save() async {
    final invalid = <ScoreCell>[];
    _controllers.forEach((cell, controller) {
      if (!_validate(controller.text).valid) invalid.add(cell);
    });
    if (invalid.isNotEmpty) {
      setState(() => _showErrors = true);
      final cell = invalid.first;
      final row = _students.indexWhere((s) => s.id == cell.studentId) + 1;
      final col = _courses.indexWhere((c) => c.id == cell.courseId) + 1;
      _showSnack('第 $row 行第 $col 列成绩超出范围（0–100，最多 1 位小数）');
      return;
    }
    final changes = _changedCells();
    if (changes.isEmpty) {
      _showSnack('没有需要保存的修改');
      return;
    }
    final provider = context.read<StudentProvider>();
    setState(() => _saving = true);
    try {
      final saved = await provider.saveScoreGrid(changes);
      if (!mounted) return;
      _showSnack('已保存 $saved 条成绩');
      Navigator.of(context).pop();
    } on AppException catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      _showSnack(e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      _showSnack('保存失败：$e');
    }
  }

  void _showSnack(String message) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.hideCurrentSnackBar();
    messenger?.showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 3)),
    );
  }

  // ---------------------------------------------------------------------------
  // 构建
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<StudentProvider>();
    final scheme = Theme.of(context).colorScheme;
    final media = MediaQuery.sizeOf(context);
    final exam = provider.currentExam;
    final width = (media.width * 0.92).clamp(320.0, media.width);
    final height = (media.height * 0.88).clamp(320.0, media.height);

    return PopScope(
      canPop: !_saving,
      child: Dialog(
        insetPadding: const EdgeInsets.all(8),
        clipBehavior: Clip.antiAlias,
        child: AnimatedPadding(
          duration: const Duration(milliseconds: 150),
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: SizedBox(
            width: width,
            height: height,
            child: Column(
              children: [
                _buildHeader(context, exam),
                Divider(
                  height: 1,
                  color: scheme.outlineVariant.withValues(alpha: 0.6),
                ),
                Expanded(child: _buildBody(context, provider)),
                Divider(
                  height: 1,
                  color: scheme.outlineVariant.withValues(alpha: 0.6),
                ),
                _buildFooter(context),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, Exam? exam) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 14, 8, 12),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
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
            child: const Icon(
              Icons.grid_on_rounded,
              color: Colors.white,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '批量录入成绩 · ${exam?.name ?? '当前考试'}',
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  '共 ${_students.length} 名学生 × ${_courses.length} 门课程 · '
                  'Tab/Enter 下一格 · Ctrl+V 粘贴 Excel 数据',
                  style: TextStyle(
                    fontSize: 10.5,
                    color: scheme.onSurfaceVariant,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: _saving ? null : () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close_rounded, size: 20),
            tooltip: '关闭',
          ),
        ],
      ),
    );
  }

  Widget _buildBody(BuildContext context, StudentProvider provider) {
    if (provider.currentExam == null) {
      return const EmptyState(
        icon: Icons.event_busy_outlined,
        title: '暂无考试场次',
        message: '请先在「课程与考试」中新增考试场次后再录入成绩',
      );
    }
    if (_courses.isEmpty) {
      return const EmptyState(
        icon: Icons.menu_book_outlined,
        title: '暂无课程',
        message: '请先在「课程与考试」中新增课程后再录入成绩',
      );
    }
    if (_students.isEmpty) {
      return const EmptyState(
        icon: Icons.groups_2_outlined,
        title: '暂无学生数据',
        message: '请先新增学生后再批量录入成绩',
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final available = constraints.maxWidth - 24;
        final flexible = (available - _studentColumnWidth) / _courses.length;
        final courseWidth = flexible.clamp(_courseColumnWidth, 220.0);
        final tableWidth = _studentColumnWidth + courseWidth * _courses.length;
        return Scrollbar(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: tableWidth,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildTableHeader(context, courseWidth),
                    const SizedBox(height: 6),
                    for (var r = 0; r < _students.length; r++)
                      _buildStudentRow(context, r, courseWidth),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildTableHeader(BuildContext context, double courseWidth) {
    final scheme = Theme.of(context).colorScheme;
    final style = TextStyle(
      fontSize: 10.5,
      fontWeight: FontWeight.w700,
      color: scheme.onSurfaceVariant,
    );
    return Container(
      height: 32,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          SizedBox(
            width: _studentColumnWidth,
            child: Padding(
              padding: const EdgeInsets.only(left: 10),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('学生', style: style),
              ),
            ),
          ),
          for (final course in _courses)
            SizedBox(
              width: courseWidth,
              child: Center(
                child: Text(
                  course.name,
                  style: style,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildStudentRow(
    BuildContext context,
    int rowIndex,
    double courseWidth,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final student = _students[rowIndex];
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(vertical: 5),
      decoration: BoxDecoration(
        color: rowIndex.isEven
            ? scheme.surfaceContainerHighest.withValues(alpha: 0.12)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: _studentColumnWidth,
            child: Padding(
              padding: const EdgeInsets.only(left: 10, right: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    student.name,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 1),
                  Text(
                    student.studentNo,
                    style: TextStyle(
                      fontSize: 9.5,
                      color: scheme.onSurfaceVariant,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ),
          for (final course in _courses)
            SizedBox(
              width: courseWidth,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: _buildCell(context, rowIndex, student, course),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCell(
    BuildContext context,
    int rowIndex,
    Student student,
    Course course,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final cell = _cellOf(student, course);
    final controller = _controllers[cell]!;
    final invalid = _isInvalid(cell);
    final validation = _validate(controller.text);
    final tooltip = invalid
        ? (validation.message ?? '成绩需在 0–100 之间')
        : '成绩 0–100，最多 1 位小数；留空表示不录入';
    return Tooltip(
      message: tooltip,
      waitDuration: const Duration(milliseconds: 400),
      child: SizedBox(
        height: 44,
        child: TextField(
          key: ValueKey('score-cell-${student.id}-${course.id}'),
          controller: controller,
          focusNode: _nodes[cell],
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: invalid ? scheme.error : null,
          ),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textInputAction: TextInputAction.next,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
            LengthLimitingTextInputFormatter(5),
          ],
          decoration: InputDecoration(
            isDense: true,
            hintText: '—',
            hintStyle: TextStyle(
              fontSize: 12,
              color: scheme.onSurfaceVariant.withValues(alpha: 0.5),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 6,
              vertical: 9,
            ),
            filled: true,
            fillColor: invalid
                ? scheme.error.withValues(alpha: 0.07)
                : scheme.surface,
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(
                color: invalid
                    ? scheme.error
                    : scheme.outlineVariant.withValues(alpha: 0.8),
                width: invalid ? 1.4 : 1,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(
                color: invalid ? scheme.error : scheme.primary,
                width: 1.4,
              ),
            ),
          ),
          onChanged: (_) => setState(() {}),
        ),
      ),
    );
  }

  Widget _buildFooter(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 14, 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '应填 $_totalCells 格 · 已填 $_filledCells 格 · 修改 $_changedCount 格',
              style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: _saving ? null : () => Navigator.of(context).pop(),
            child: const Text('取消'),
          ),
          const SizedBox(width: 8),
          FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: _saving
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.save_outlined, size: 17),
            label: Text(_saving ? '保存中' : '保存成绩'),
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, AppBreakpoints.minTapTarget),
              padding: const EdgeInsets.symmetric(horizontal: 16),
            ),
          ),
        ],
      ),
    );
  }
}
