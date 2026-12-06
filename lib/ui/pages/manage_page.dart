import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../../models/entities.dart';
import '../../providers/student_provider.dart';
import '../dialogs/confirm_dialog.dart';
import '../dialogs/score_grid_dialog.dart';
import '../responsive.dart';
import '../widgets/common.dart';

/// 课程与考试管理页：维护课程（名称 / 学分 / 排序）与考试场次（名称 / 日期 / 次序）。
///
/// 布局：
/// - 宽屏且窗口足够宽（≥ 1180dp）：课程管理与考试管理左右并排，便于对照维护；
/// - 其余情况：两张卡片上下堆叠，避免窄列把表格列挤到溢出。
///
/// 删除课程 / 考试会级联删除成绩记录，删除前用 ConfirmDialog 明确告知影响行数。
class ManagePage extends StatefulWidget {
  const ManagePage({super.key});

  @override
  State<ManagePage> createState() => _ManagePageState();
}

class _ManagePageState extends State<ManagePage> {
  /// 两张卡片并排所需的最小窗口宽度（低于该值时上下堆叠）。
  static const double _sideBySideWidth = 1180;

  // ---------------------------------------------------------------------------
  // 新增 / 编辑
  // ---------------------------------------------------------------------------

  Future<void> _openCourseForm(Course? initial) async {
    final saved = await showManageFormDialog(
      context,
      kind: ManageEntityKind.course,
      course: initial,
    );
    if (saved != true || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(initial == null ? '已新增课程' : '已保存课程修改')),
    );
  }

  Future<void> _openExamForm(Exam? initial) async {
    final saved = await showManageFormDialog(
      context,
      kind: ManageEntityKind.exam,
      exam: initial,
    );
    if (saved != true || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(initial == null ? '已新增考试场次' : '已保存考试修改')),
    );
  }

  // ---------------------------------------------------------------------------
  // 删除（含级联影响提示）
  // ---------------------------------------------------------------------------

  Future<void> _deleteCourse(StudentProvider provider, Course course) async {
    final affected = provider.totalScoreCountOfCourse(course.id);
    final ok = await showConfirmDialog(
      context,
      title: '删除课程',
      message:
          '删除课程「${course.name}」将同时删除所有班级中该课程的 $affected 条成绩记录，'
          '且不可恢复。',
      confirmText: '删除',
      danger: true,
      icon: Icons.delete_outline_rounded,
    );
    if (ok != true || !mounted) return;
    try {
      final deleted = await provider.deleteCourse(course);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('已删除课程「${course.name}」及 $deleted 条成绩记录')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Future<void> _deleteExam(StudentProvider provider, Exam exam) async {
    final affected = provider.totalScoreCountOfExam(exam.id);
    final wasCurrent = provider.currentExam?.id == exam.id;
    final ok = await showConfirmDialog(
      context,
      title: '删除考试场次',
      message:
          '删除考试「${exam.name}」将同时删除所有班级中该场次的 $affected 条成绩记录，'
          '且不可恢复。'
          '${wasCurrent ? '\n删除后系统会自动切换到剩余场次中次序最大的一场。' : ''}',
      confirmText: '删除',
      danger: true,
      icon: Icons.event_busy_outlined,
    );
    if (ok != true || !mounted) return;
    try {
      final deleted = await provider.deleteExam(exam);
      if (!mounted) return;
      final current = provider.currentExam;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '已删除考试「${exam.name}」及 $deleted 条成绩记录'
            '${current == null ? '，当前已无考试场次' : '，当前考试：${current.name}'}',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  // ---------------------------------------------------------------------------
  // 页面结构
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<StudentProvider>();
    final scheme = Theme.of(context).colorScheme;
    final compact = context.isCompactLayout;
    final sideBySide =
        !compact && MediaQuery.sizeOf(context).width >= _sideBySideWidth;

    final courseCard = _buildCourseCard(context, provider);
    final examCard = _buildExamCard(context, provider);

    return SingleChildScrollView(
      padding: context.pagePadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildIntro(context, provider),
          SizedBox(height: compact ? 12 : 16),
          if (sideBySide)
            EqualHeightRow(left: courseCard, right: examCard)
          else ...[
            courseCard,
            const SizedBox(height: 14),
            examCard,
          ],
          const SizedBox(height: 14),
          Text(
            '提示：删除课程 / 考试会级联删除关联成绩记录（外键 ON DELETE CASCADE），'
            '删除前请确认影响范围；学分直接参与「学分加权平均分」计算，'
            '排序 / 次序用于控制列表与考试场次的先后顺序。',
            style: TextStyle(
              fontSize: 10.5,
              height: 1.6,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIntro(BuildContext context, StudentProvider provider) {
    final scheme = Theme.of(context).colorScheme;
    final palette = context.palette;
    final compact = context.isCompactLayout;
    final intro = Row(
      children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                scheme.primary.withValues(alpha: 0.19),
                scheme.secondary.withValues(alpha: 0.08),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: scheme.primary.withValues(alpha: 0.13)),
          ),
          child: Icon(
            Icons.auto_stories_rounded,
            size: 22,
            color: scheme.primary,
          ),
        ),
        const SizedBox(width: 13),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '课程与考试场次维护',
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.1,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                '当前 ${provider.courses.length} 门课程 · ${provider.exams.length} 场考试'
                ' · 课程学分合计 ${_totalCredit(provider).toStringAsFixed(1)} 学分',
                style: TextStyle(
                  fontSize: 10.5,
                  height: 1.5,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
    final badges = Wrap(
      spacing: 7,
      runSpacing: 7,
      children: [
        Pill(
          label: '${provider.courses.length} 门课程',
          color: scheme.primary,
          icon: Icons.menu_book_outlined,
        ),
        Pill(
          label: '${provider.exams.length} 场考试',
          color: scheme.secondary,
          icon: Icons.event_note_rounded,
        ),
        Pill(
          label: '${_totalCredit(provider).toStringAsFixed(1)} 学分',
          color: palette.success,
          icon: Icons.workspace_premium_outlined,
        ),
      ],
    );
    return Container(
      padding: EdgeInsets.all(compact ? 15 : 18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            scheme.primary.withValues(alpha: 0.08),
            scheme.secondary.withValues(alpha: 0.035),
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: scheme.primary.withValues(alpha: 0.12)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < 720) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                intro,
                const SizedBox(height: 12),
                badges,
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: _quickEntryButton(context),
                ),
              ],
            );
          }
          return Row(
            children: [
              Expanded(child: intro),
              const SizedBox(width: 18),
              badges,
              const SizedBox(width: 12),
              _quickEntryButton(context),
            ],
          );
        },
      ),
    );
  }

  Widget _quickEntryButton(BuildContext context) {
    return FilledButton.icon(
      onPressed: () => showScoreGridDialog(context),
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 42),
        padding: const EdgeInsets.symmetric(horizontal: 14),
      ),
      icon: const Icon(Icons.grid_on_rounded, size: 16),
      label: const Text('批量录入'),
    );
  }

  double _totalCredit(StudentProvider provider) {
    var sum = 0.0;
    for (final course in provider.courses) {
      sum += course.credit;
    }
    return sum;
  }

  // ---------------------------------------------------------------------------
  // 课程管理卡片
  // ---------------------------------------------------------------------------

  Widget _buildCourseCard(BuildContext context, StudentProvider provider) {
    final courses = provider.courses;
    // 窄屏（手机 < 600dp）改用信息条目，避免把桌面 5 列表格挤进 360dp。
    final compactRows = MediaQuery.sizeOf(context).width < 600;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            title: '课程管理',
            subtitle: '学分参与加权平均分计算',
            icon: Icons.menu_book_outlined,
            trailing: _addButton(
              label: '新增课程',
              onPressed: () => _openCourseForm(null),
            ),
          ),
          const SizedBox(height: 12),
          if (courses.isEmpty)
            EmptyState(
              icon: Icons.menu_book_outlined,
              title: '暂无课程',
              message: '新增课程后即可在成绩录入、批量录入与成绩单中使用',
              compact: true,
              action: OutlinedButton.icon(
                onPressed: () => _openCourseForm(null),
                icon: const Icon(Icons.add_rounded, size: 16),
                label: const Text('新增课程'),
              ),
            )
          else ...[
            if (compactRows)
              for (var i = 0; i < courses.length; i++)
                _courseMobileRow(
                  context,
                  provider,
                  courses[i],
                  last: i == courses.length - 1,
                )
            else ...[
              _tableHeader(context, const [
                _Column(label: '名称', flex: 4),
                _Column(label: '学分', width: 46),
                _Column(label: '排序', width: 40),
                _Column(label: '参考人数', width: 58),
                _Column(label: '操作', width: 88, align: TextAlign.right),
              ]),
              for (var i = 0; i < courses.length; i++)
                _courseRow(
                  context,
                  provider,
                  courses[i],
                  last: i == courses.length - 1,
                ),
            ],
            const SizedBox(height: 10),
            _footnote(
              context,
              '共 ${courses.length} 门课程 · 合计 ${_totalCredit(provider).toStringAsFixed(1)} 学分',
            ),
          ],
        ],
      ),
    );
  }

  Widget _courseRow(
    BuildContext context,
    StudentProvider provider,
    Course course, {
    required bool last,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        SizedBox(
          height: 46,
          child: Row(
            children: [
              Expanded(
                flex: 4,
                child: Text(
                  course.name,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              SizedBox(
                width: 46,
                child: Text(
                  course.credit.toStringAsFixed(1),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              SizedBox(
                width: 40,
                child: Text(
                  '${course.sortOrder}',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              SizedBox(
                width: 58,
                child: Text(
                  '${provider.studentCountOfCourse(course.id)} 人',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              SizedBox(
                width: 88,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    AppIconAction(
                      icon: Icons.edit_outlined,
                      tooltip: '编辑课程',
                      iconSize: 17,
                      onPressed: () => _openCourseForm(course),
                    ),
                    AppIconAction(
                      icon: Icons.delete_outline_rounded,
                      tooltip: '删除课程',
                      iconSize: 17,
                      color: scheme.error,
                      onPressed: () => _deleteCourse(provider, course),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (!last)
          Divider(
            height: 1,
            color: scheme.outlineVariant.withValues(alpha: 0.45),
          ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 窄屏：课程 / 考试信息条目（替代被挤压的桌面表格）
  // ---------------------------------------------------------------------------

  Widget _courseMobileRow(
    BuildContext context,
    StudentProvider provider,
    Course course, {
    required bool last,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: EdgeInsets.only(bottom: last ? 0 : 10),
      padding: const EdgeInsets.fromLTRB(13, 8, 7, 11),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.55),
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  course.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              AppIconAction(
                icon: Icons.edit_outlined,
                tooltip: '编辑课程',
                iconSize: 17,
                onPressed: () => _openCourseForm(course),
              ),
              AppIconAction(
                icon: Icons.delete_outline_rounded,
                tooltip: '删除课程',
                iconSize: 17,
                color: scheme.error,
                onPressed: () => _deleteCourse(provider, course),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: _mobileMeta(
                  context,
                  Icons.workspace_premium_outlined,
                  '学分 ${course.credit.toStringAsFixed(1)}',
                ),
              ),
              Expanded(
                child: _mobileMeta(
                  context,
                  Icons.sort_rounded,
                  '排序 ${course.sortOrder}',
                ),
              ),
              Expanded(
                child: _mobileMeta(
                  context,
                  Icons.groups_2_outlined,
                  '${provider.studentCountOfCourse(course.id)} 人参考',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _examMobileRow(
    BuildContext context,
    StudentProvider provider,
    Exam exam, {
    required bool last,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final isCurrent = provider.currentExam?.id == exam.id;
    return Container(
      margin: EdgeInsets.only(bottom: last ? 0 : 10),
      padding: const EdgeInsets.fromLTRB(13, 8, 7, 11),
      decoration: BoxDecoration(
        color: isCurrent
            ? scheme.primary.withValues(alpha: 0.055)
            : scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isCurrent
              ? scheme.primary.withValues(alpha: 0.22)
              : scheme.outlineVariant.withValues(alpha: 0.55),
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        exam.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (isCurrent) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.primary.withValues(alpha: 0.11),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '当前',
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            color: scheme.primary,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              AppIconAction(
                icon: Icons.edit_outlined,
                tooltip: '编辑考试',
                iconSize: 17,
                onPressed: () => _openExamForm(exam),
              ),
              AppIconAction(
                icon: Icons.delete_outline_rounded,
                tooltip: '删除考试',
                iconSize: 17,
                color: scheme.error,
                onPressed: () => _deleteExam(provider, exam),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                flex: 2,
                child: _mobileMeta(
                  context,
                  Icons.calendar_month_outlined,
                  exam.date,
                ),
              ),
              Expanded(
                child: _mobileMeta(
                  context,
                  Icons.sort_rounded,
                  '次序 ${exam.seq}',
                ),
              ),
              Expanded(
                flex: 2,
                child: _mobileMeta(
                  context,
                  Icons.fact_check_outlined,
                  '${provider.scoreCountOfExam(exam.id)} 条成绩',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _mobileMeta(BuildContext context, IconData icon, String label) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(icon, size: 14, color: scheme.primary.withValues(alpha: 0.72)),
        const SizedBox(width: 5),
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 10.5, color: scheme.onSurfaceVariant),
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 考试管理卡片
  // ---------------------------------------------------------------------------

  Widget _buildExamCard(BuildContext context, StudentProvider provider) {
    final exams = provider.sortedExams;
    // 窄屏（手机 < 600dp）同样改用信息条目。
    final compactRows = MediaQuery.sizeOf(context).width < 600;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SectionHeader(
                title: '考试管理',
                subtitle: '次序决定考试先后与趋势横轴',
                icon: Icons.event_note_outlined,
                trailing: _addButton(
                  label: '新增考试',
                  onPressed: () => _openExamForm(null),
                ),
              ),
              const SizedBox(height: 12),
              if (exams.isEmpty)
                EmptyState(
                  icon: Icons.event_busy_outlined,
                  title: '暂无考试场次',
                  message: '新增考试后即可录入、分析该场次的成绩',
                  compact: true,
                  action: OutlinedButton.icon(
                    onPressed: () => _openExamForm(null),
                    icon: const Icon(Icons.add_rounded, size: 16),
                    label: const Text('新增考试'),
                  ),
                )
              else ...[
                if (compactRows)
                  for (var i = 0; i < exams.length; i++)
                    _examMobileRow(
                      context,
                      provider,
                      exams[i],
                      last: i == exams.length - 1,
                    )
                else ...[
                  _tableHeader(context, const [
                    _Column(label: '名称', flex: 4),
                    _Column(label: '日期', width: 78),
                    _Column(label: '次序', width: 36),
                    _Column(label: '成绩条数', width: 56),
                    _Column(label: '操作', width: 88, align: TextAlign.right),
                  ]),
                  for (var i = 0; i < exams.length; i++)
                    _examRow(
                      context,
                      provider,
                      exams[i],
                      last: i == exams.length - 1,
                    ),
                ],
              ],
            ],
          ),
          if (exams.isNotEmpty) ...[
            const SizedBox(height: 14),
            _examInsight(context, provider),
            const SizedBox(height: 10),
            _examTimeline(context, provider),
          ],
          if (exams.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: _footnote(
                context,
                '共 ${exams.length} 场考试 · 成绩记录 ${_examScoreTotal(provider)} 条',
              ),
            ),
        ],
      ),
    );
  }

  int _examScoreTotal(StudentProvider provider) {
    var total = 0;
    for (final exam in provider.exams) {
      total += provider.scoreCountOfExam(exam.id);
    }
    return total;
  }

  Widget _examInsight(BuildContext context, StudentProvider provider) {
    final scheme = Theme.of(context).colorScheme;
    final palette = context.palette;
    final exam = provider.currentExam ?? provider.sortedExams.last;
    final count = provider.scoreCountOfExam(exam.id);
    final expected = provider.students.length * provider.courses.length;
    final progress = expected == 0 ? 0.0 : (count / expected).clamp(0.0, 1.0);
    Widget stat(String label, String value, String unit) {
      return Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(fontSize: 9, color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 2),
            Text.rich(
              TextSpan(
                text: value,
                style: const TextStyle(
                  fontFamily: 'Manrope',
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
                children: [
                  TextSpan(
                    text: ' $unit',
                    style: TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 8.5,
                      fontWeight: FontWeight.w500,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      decoration: BoxDecoration(
        color: scheme.primary.withValues(alpha: 0.045),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: scheme.primary.withValues(alpha: 0.12)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.fact_check_outlined, size: 15, color: scheme.primary),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  '本次考试录入概况',
                  style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700),
                ),
              ),
              Pill(
                label: progress >= 0.999 ? '已录入' : '待补录',
                color: progress >= 0.999 ? palette.success : palette.warning,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              stat('参考学生', '${provider.stats.total}', '人'),
              stat('成绩条数', '$count', '条'),
              stat('班级均分', provider.stats.average.toStringAsFixed(1), '分'),
              stat('及格率', provider.stats.passRate.toStringAsFixed(0), '%'),
            ],
          ),
          const SizedBox(height: 5),
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 5,
                    backgroundColor: scheme.surfaceContainerHighest,
                    valueColor: AlwaysStoppedAnimation<Color>(scheme.primary),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${exam.name} · $count / $expected 条',
                style: TextStyle(fontSize: 8.5, color: scheme.onSurfaceVariant),
              ),
              const SizedBox(width: 4),
              TextButton(
                onPressed: () => showScoreGridDialog(context),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  minimumSize: const Size(0, 28),
                ),
                child: const Text('去录入', style: TextStyle(fontSize: 10)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _examTimeline(BuildContext context, StudentProvider provider) {
    final scheme = Theme.of(context).colorScheme;
    final exams = provider.sortedExams;
    if (exams.length < 2) return const SizedBox.shrink();
    final nodes = <Widget>[];
    for (var i = 0; i < exams.length; i++) {
      if (i > 0) {
        final prev = DateTime.tryParse(exams[i - 1].date);
        final next = DateTime.tryParse(exams[i].date);
        final days = prev == null || next == null
            ? null
            : next.difference(prev).inDays;
        nodes.add(
          Expanded(
            child: Column(
              children: [
                Container(
                  height: 1,
                  color: scheme.outlineVariant.withValues(alpha: 0.7),
                ),
                const SizedBox(height: 4),
                Text(
                  days == null ? '—' : '$days 天',
                  style: TextStyle(fontSize: 8, color: scheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
        );
      }
      nodes.add(
        SizedBox(
          width: 78,
          child: Column(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: i == exams.length - 1
                      ? scheme.primary
                      : scheme.primary.withValues(alpha: 0.45),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                exams[i].name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                exams[i].date.substring(5),
                style: TextStyle(fontSize: 8, color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.45),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.timeline_rounded, size: 14, color: scheme.primary),
              const SizedBox(width: 6),
              const Text(
                '考试节奏',
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700),
              ),
              const Spacer(),
              Text(
                '共 ${exams.length} 场',
                style: TextStyle(fontSize: 8.5, color: scheme.onSurfaceVariant),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: nodes),
        ],
      ),
    );
  }

  Widget _examRow(
    BuildContext context,
    StudentProvider provider,
    Exam exam, {
    required bool last,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final isCurrent = provider.currentExam?.id == exam.id;
    return Column(
      children: [
        SizedBox(
          height: 46,
          child: Row(
            children: [
              Expanded(
                flex: 4,
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        exam.name,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (isCurrent) ...[
                      const SizedBox(width: 5),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Text(
                          '当前',
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                            color: scheme.primary,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              SizedBox(
                width: 78,
                child: Text(
                  exam.date,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    color: scheme.onSurfaceVariant,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              SizedBox(
                width: 36,
                child: Text(
                  '${exam.seq}',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              SizedBox(
                width: 56,
                child: Text(
                  '${provider.scoreCountOfExam(exam.id)}',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              SizedBox(
                width: 88,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    AppIconAction(
                      icon: Icons.edit_outlined,
                      tooltip: '编辑考试',
                      iconSize: 17,
                      onPressed: () => _openExamForm(exam),
                    ),
                    AppIconAction(
                      icon: Icons.delete_outline_rounded,
                      tooltip: '删除考试',
                      iconSize: 17,
                      color: scheme.error,
                      onPressed: () => _deleteExam(provider, exam),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (!last)
          Divider(
            height: 1,
            color: scheme.outlineVariant.withValues(alpha: 0.45),
          ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 表格通用部件
  // ---------------------------------------------------------------------------

  Widget _addButton({required String label, required VoidCallback onPressed}) {
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: const Icon(Icons.add_rounded, size: 16),
      label: Text(label, style: const TextStyle(fontSize: 12)),
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 11),
        minimumSize: const Size(0, AppBreakpoints.minTapTarget),
        visualDensity: VisualDensity.compact,
      ),
    );
  }

  Widget _tableHeader(BuildContext context, List<_Column> columns) {
    final scheme = Theme.of(context).colorScheme;
    final style = TextStyle(
      fontSize: 10.5,
      fontWeight: FontWeight.w700,
      color: scheme.onSurfaceVariant,
      letterSpacing: 0.1,
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 0, vertical: 8),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Row(
          children: [
            for (final column in columns)
              if (column.flex != null)
                Expanded(
                  flex: column.flex!,
                  child: Text(
                    column.label,
                    style: style,
                    textAlign: column.align,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                )
              else
                SizedBox(
                  width: column.width,
                  child: Text(
                    column.label,
                    style: style,
                    textAlign: column.align,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
          ],
        ),
      ),
    );
  }

  Widget _footnote(BuildContext context, String text) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 10.5,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    );
  }
}

/// 表格列定义：[flex] 与 [width] 二选一。
class _Column {
  const _Column({
    required this.label,
    this.width,
    this.flex,
    this.align = TextAlign.left,
  });

  final String label;
  final double? width;
  final int? flex;
  final TextAlign align;
}

/// 可管理的实体类型。
enum ManageEntityKind { course, exam }

/// 打开课程 / 考试的“新增 / 编辑”表单。
///
/// 返回 true 表示保存成功（已写入数据库并刷新 Provider）。
Future<bool?> showManageFormDialog(
  BuildContext context, {
  required ManageEntityKind kind,
  Course? course,
  Exam? exam,
}) {
  return showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => ManageFormDialog(kind: kind, course: course, exam: exam),
  );
}

/// 课程与考试共用的表单弹窗（一个可复用表单）。
///
/// 课程字段：名称（必填、唯一）、学分（0.5–10，步长 0.5）、排序（1–99）。
/// 考试字段：名称（必填、唯一）、日期（YYYY-MM-DD，必填）、次序（1–99）。
class ManageFormDialog extends StatefulWidget {
  const ManageFormDialog({
    super.key,
    required this.kind,
    this.course,
    this.exam,
  });

  final ManageEntityKind kind;
  final Course? course;
  final Exam? exam;

  bool get isExam => kind == ManageEntityKind.exam;

  bool get isEditing => isExam ? exam != null : course != null;

  @override
  State<ManageFormDialog> createState() => _ManageFormDialogState();
}

class _ManageFormDialogState extends State<ManageFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _orderCtrl;
  late final TextEditingController _dateCtrl;
  late double _credit;
  String? _submitError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final provider = context.read<StudentProvider>();
    final course = widget.course;
    final exam = widget.exam;
    _nameCtrl = TextEditingController(text: course?.name ?? exam?.name ?? '');
    _orderCtrl = TextEditingController(
      text: widget.isExam
          ? '${exam?.seq ?? _nextSeq(provider)}'
          : '${course?.sortOrder ?? provider.courses.length + 1}',
    );
    _dateCtrl = TextEditingController(text: exam?.date ?? _today());
    _credit = course?.credit ?? 2.0;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _orderCtrl.dispose();
    _dateCtrl.dispose();
    super.dispose();
  }

  static String _today() {
    final now = DateTime.now();
    String two(int value) => value.toString().padLeft(2, '0');
    return '${now.year}-${two(now.month)}-${two(now.day)}';
  }

  int _nextSeq(StudentProvider provider) {
    var max = 0;
    for (final exam in provider.exams) {
      if (exam.seq > max) max = exam.seq;
    }
    return max + 1;
  }

  String get _title {
    if (widget.isExam) {
      return widget.isEditing ? '编辑考试场次' : '新增考试场次';
    }
    return widget.isEditing ? '编辑课程' : '新增课程';
  }

  String? _validateName(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) {
      return widget.isExam ? '请输入考试名称' : '请输入课程名称';
    }
    if (text.length > 30) return '名称不能超过 30 个字符';
    final provider = context.read<StudentProvider>();
    final duplicated = widget.isExam
        ? provider.exams.any((e) => e.name == text && e.id != widget.exam?.id)
        : provider.courses.any(
            (c) => c.name == text && c.id != widget.course?.id,
          );
    if (duplicated) return '名称已存在';
    return null;
  }

  String? _validateOrder(String? value) {
    final text = (value ?? '').trim();
    final label = widget.isExam ? '次序' : '排序';
    if (text.isEmpty) return '请输入$label';
    final parsed = int.tryParse(text);
    if (parsed == null) return '$label必须为整数';
    if (parsed < 1 || parsed > 99) return '$label需在 1–99 之间';
    return null;
  }

  String? _validateDate(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return '请选择考试日期';
    final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(text);
    if (match == null) return '日期格式应为 YYYY-MM-DD';
    final year = int.parse(match.group(1)!);
    final month = int.parse(match.group(2)!);
    final day = int.parse(match.group(3)!);
    final date = DateTime(year, month, day);
    if (date.year != year || date.month != month || date.day != day) {
      return '日期无效，请检查年月日';
    }
    return null;
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final provider = context.read<StudentProvider>();
    final name = _nameCtrl.text.trim();
    final order = int.parse(_orderCtrl.text.trim());
    setState(() {
      _saving = true;
      _submitError = null;
    });
    try {
      if (widget.isExam) {
        if (widget.exam == null) {
          await provider.addExam(
            name: name,
            date: _dateCtrl.text.trim(),
            seq: order,
          );
        } else {
          await provider.updateExam(
            Exam(
              id: widget.exam!.id,
              name: name,
              date: _dateCtrl.text.trim(),
              seq: order,
            ),
          );
        }
      } else {
        if (widget.course == null) {
          await provider.addCourse(
            name: name,
            credit: _credit,
            sortOrder: order,
          );
        } else {
          await provider.updateCourse(
            Course(
              id: widget.course!.id,
              name: name,
              credit: _credit,
              sortOrder: order,
            ),
          );
        }
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on AppException catch (e) {
      if (!mounted) return;
      setState(() => _submitError = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _submitError = '保存失败：$e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AppDialogFrame(
      wideWidth: 520,
      wideHeight: widget.isExam ? 600 : 560,
      canPop: !_saving,
      header: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 12, 16),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: scheme.primary.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(
                widget.isExam
                    ? Icons.event_note_rounded
                    : Icons.menu_book_rounded,
                size: 20,
                color: scheme.primary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    widget.isExam
                        ? '名称唯一，日期格式 YYYY-MM-DD，次序 1–99'
                        : '名称唯一，学分 0.5–10（步长 0.5），排序 1–99',
                    style: TextStyle(
                      fontSize: 10.5,
                      color: scheme.onSurfaceVariant,
                    ),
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
      ),
      footer: Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 16, 12),
        child: Row(
          children: [
            const Spacer(),
            TextButton(
              onPressed: _saving ? null : () => Navigator.of(context).pop(),
              child: const Text('取消'),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('保存'),
            ),
          ],
        ),
      ),
      body: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_submitError != null) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: scheme.error.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: scheme.error.withValues(alpha: 0.25),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.error_outline_rounded,
                      size: 15,
                      color: scheme.error,
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        _submitError!,
                        style: TextStyle(fontSize: 11.5, color: scheme.error),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            TextFormField(
              key: const ValueKey('manage-name-field'),
              controller: _nameCtrl,
              autofocus: true,
              maxLength: 30,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: widget.isExam ? '考试名称' : '课程名称',
                hintText: widget.isExam ? '如：期末考试' : '如：数据结构',
                counterText: '',
                prefixIcon: Icon(
                  widget.isExam ? Icons.event_rounded : Icons.menu_book_rounded,
                  size: 18,
                ),
              ),
              validator: _validateName,
            ),
            const SizedBox(height: 14),
            if (widget.isExam) ...[
              TextFormField(
                key: const ValueKey('manage-date-field'),
                controller: _dateCtrl,
                keyboardType: TextInputType.datetime,
                textInputAction: TextInputAction.next,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9\-]')),
                  LengthLimitingTextInputFormatter(10),
                ],
                decoration: InputDecoration(
                  labelText: '考试日期',
                  hintText: 'YYYY-MM-DD',
                  prefixIcon: const Icon(
                    Icons.calendar_today_rounded,
                    size: 17,
                  ),
                  suffixIcon: TextButton(
                    onPressed: () {
                      _dateCtrl.text = _today();
                    },
                    child: const Text('今天', style: TextStyle(fontSize: 11.5)),
                  ),
                ),
                validator: _validateDate,
              ),
              const SizedBox(height: 14),
            ],
            if (!widget.isExam) ...[
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '学分',
                      style: TextStyle(
                        fontSize: 13,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  Text(
                    '${_credit.toStringAsFixed(1)} 学分',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: scheme.primary,
                    ),
                  ),
                ],
              ),
              Slider(
                key: const ValueKey('manage-credit-slider'),
                value: _credit,
                min: 0.5,
                max: 10,
                divisions: 19,
                label: _credit.toStringAsFixed(1),
                onChanged: (value) => setState(() => _credit = value),
              ),
              const SizedBox(height: 2),
            ],
            TextFormField(
              key: const ValueKey('manage-order-field'),
              controller: _orderCtrl,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.done,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(2),
              ],
              decoration: InputDecoration(
                labelText: widget.isExam ? '次序' : '排序',
                hintText: '1–99',
                helperText: widget.isExam
                    ? '数值越小越早，用于趋势与预测的横轴顺序'
                    : '数值越小越靠前，用于表格与成绩单的课程顺序',
                prefixIcon: const Icon(Icons.sort_rounded, size: 18),
              ),
              onFieldSubmitted: (_) => _save(),
              validator: _validateOrder,
            ),
          ],
        ),
      ),
    );
  }
}
