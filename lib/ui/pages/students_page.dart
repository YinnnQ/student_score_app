import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../../models/analysis.dart';
import '../../models/entities.dart';
import '../../providers/student_provider.dart';
import '../../services/file_exchange_service.dart';
import '../../services/report_export_service.dart';
import '../dialogs/confirm_dialog.dart';
import '../dialogs/csv_import_dialog.dart';
import '../dialogs/score_detail_dialog.dart';
import '../dialogs/score_grid_dialog.dart';
import '../dialogs/student_form_dialog.dart';
import '../responsive.dart';
import '../widgets/charts.dart';
import '../widgets/common.dart';
import 'report_card_page.dart';

/// 学生在表格中显示的课程简称。
String _shortCourseName(String name) {
  switch (name) {
    case '高等数学':
      return '高数';
    case '大学英语':
      return '英语';
    case '程序设计基础':
      return '程序';
    case '数据结构':
      return '数构';
    case '人工智能导论':
      return 'AI';
    case '数据库原理':
      return '数据库';
    case '操作系统':
      return '操作';
    case '计算机网络':
      return '网络';
    default:
      return name.length <= 3 ? name : name.substring(0, 3);
  }
}

/// 学生管理页：搜索、筛选、排序、增删改查与导出。
///
/// 双端差异：
/// - 宽屏（Windows）：完整表格（排名 / 学生信息 / 各科成绩 / 均分 / 等级 / 趋势 / 预警 / 操作）；
/// - 窄屏（Android）：改为单列学生卡片列表，只保留姓名、学号、均分、等级、预警与操作，
///   避免表格横向溢出。
class StudentsPage extends StatefulWidget {
  const StudentsPage({super.key});

  @override
  State<StudentsPage> createState() => StudentsPageState();
}

/// 工具栏四个按钮的统一宽度：同高同宽，视觉上像一排等宽键。
const double _toolbarButtonWidth = 128.0;

class StudentsPageState extends State<StudentsPage> {
  final _searchCtrl = TextEditingController();
  final _searchFocus = FocusNode();
  Timer? _searchDebounce;

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchCtrl.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  /// 输入停止 150ms 后再过滤，避免逐字符触发整页重建。
  void _onSearchChanged(StudentProvider provider, String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 150), () {
      if (!mounted) return;
      provider.setQuery(value);
    });
  }

  void _submitSearch(StudentProvider provider, String value) {
    _searchDebounce?.cancel();
    provider.setQuery(value);
    _searchFocus.unfocus();
  }

  /// 聚焦搜索框：Ctrl+F 与页内快捷入口使用。
  ///
  /// 已有搜索词时全选，方便直接覆盖输入；没有内容时把光标放到末尾。
  void focusSearch() {
    if (!mounted) return;
    _searchFocus.requestFocus();
    if (_searchCtrl.text.isNotEmpty) {
      _searchCtrl.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _searchCtrl.text.length,
      );
    }
  }

  /// 清空搜索并保持焦点，符合“边搜边改”的使用习惯。
  void _clearSearch(StudentProvider provider) {
    _searchDebounce?.cancel();
    _searchCtrl.clear();
    provider.setQuery('');
    _searchFocus.requestFocus();
  }

  Future<void> _export(StudentProvider provider, {bool excel = true}) async {
    try {
      final path = excel
          ? await provider.exportXlsx()
          : await provider.exportCsv();
      if (!mounted) return;
      final canShare = FileExchangeService.canShare;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(canShare ? '成绩单已导出，可分享到其他应用' : '成绩单已导出：$path'),
          duration: const Duration(seconds: 6),
          action: canShare
              ? SnackBarAction(
                  label: '分享',
                  onPressed: () =>
                      _shareFile(path, excel ? '学生成绩单 Excel' : '学生成绩单 CSV'),
                )
              : SnackBarAction(
                  label: '打开文件夹',
                  onPressed: () => ReportExportService.openInExplorer(path),
                ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('导出失败：$e')));
    }
  }

  Future<void> _shareFile(String path, String text) async {
    try {
      await FileExchangeService.shareFile(path, text: text);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('分享失败：$e')));
    }
  }

  Future<void> _delete(StudentProvider provider, StudentAnalysis item) async {
    final ok = await showConfirmDialog(
      context,
      title: '删除学生记录',
      message:
          '确定要删除 ${item.student.name}（${item.student.studentNo}）吗？\n'
          '删除后该学生的全部成绩记录将一并从本地数据库中移除，可通过提示条中的“撤销”恢复。',
      confirmText: '删除',
      danger: true,
      icon: Icons.delete_outline_rounded,
    );
    if (!ok || !mounted) return;
    try {
      await provider.deleteStudent(item);
      if (!mounted) return;
      final targetExam = provider.undoExamName;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '已删除 ${item.student.name} 的记录'
            '${targetExam == null ? '' : '（可恢复到「$targetExam」）'}',
          ),
          duration: const Duration(seconds: 5),
          action: provider.hasUndo
              ? SnackBarAction(
                  label: '撤销',
                  onPressed: () async {
                    if (!provider.hasUndo) {
                      if (!mounted) return;
                      ScaffoldMessenger.of(
                        context,
                      ).showSnackBar(const SnackBar(content: Text('撤销已失效')));
                      return;
                    }
                    try {
                      await provider.undoDelete();
                      if (!mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            '已撤销删除${targetExam == null ? '' : '，成绩恢复到「$targetExam」'}',
                          ),
                        ),
                      );
                    } catch (e) {
                      if (!mounted) return;
                      ScaffoldMessenger.of(
                        context,
                      ).showSnackBar(SnackBar(content: Text('撤销失败：$e')));
                    }
                  },
                )
              : null,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Future<void> _openDetail(StudentAnalysis item) {
    return showDialog<void>(
      context: context,
      builder: (_) => ScoreDetailDialog(analysis: item),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<StudentProvider>();
    final scheme = Theme.of(context).colorScheme;
    final list = provider.visibleAnalyses;
    final compact = context.isCompactLayout;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        compact ? 14 : 24,
        compact ? 12 : 20,
        compact ? 14 : 24,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildToolbar(context, provider, scheme),
          SizedBox(height: compact ? 10 : 14),
          Expanded(
            child: compact
                ? _buildCardList(context, provider, scheme, list)
                : AppCard(
                    padding: EdgeInsets.zero,
                    radius: 20,
                    child: _buildTable(context, provider, scheme, list),
                  ),
          ),
          // 移动端的 FAB 遮挡由列表底部的内边距解决，这里只保留少量留白，
          // 避免小屏（如横屏 360dp 高）时固定间距把列表高度挤成负数。
          SizedBox(height: compact ? 8 : 14),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 工具栏
  // ---------------------------------------------------------------------------

  Widget _buildToolbar(
    BuildContext context,
    StudentProvider provider,
    ColorScheme scheme,
  ) {
    final compact = context.isCompactLayout;
    if (compact) {
      // 窄屏：搜索 + 排序 + 更多操作合为一张工具栏，筛选横向滚动，
      // 把更多高度留给学生列表。
      return AppCard(
        padding: const EdgeInsets.fromLTRB(11, 11, 11, 10),
        radius: 18,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 44,
                    child: TextField(
                      key: const ValueKey('student-search-field'),
                      controller: _searchCtrl,
                      focusNode: _searchFocus,
                      onChanged: (value) => _onSearchChanged(provider, value),
                      onSubmitted: (value) => _submitSearch(provider, value),
                      style: const TextStyle(fontSize: 12.5),
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        hintText: '搜索姓名 / 学号 / 班级',
                        prefixIcon: const Icon(Icons.search_rounded, size: 18),
                        suffixIcon: provider.query.isEmpty
                            ? null
                            : IconButton(
                                icon: const Icon(Icons.close_rounded, size: 16),
                                onPressed: () => _clearSearch(provider),
                              ),
                        contentPadding: const EdgeInsets.symmetric(vertical: 9),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 7),
                _sortButton(
                  context,
                  provider,
                  scheme,
                  height: 44,
                  iconOnly: true,
                ),
                const SizedBox(width: 7),
                PopupMenuButton<String>(
                  tooltip: '更多操作',
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  onSelected: (value) {
                    if (value == 'grid') showScoreGridDialog(context);
                    if (value == 'export') _export(provider);
                  },
                  itemBuilder: (context) => const [
                    PopupMenuItem(
                      value: 'grid',
                      child: ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.grid_on_rounded, size: 19),
                        title: Text('批量录入', style: TextStyle(fontSize: 12.5)),
                      ),
                    ),
                    PopupMenuItem(
                      value: 'export',
                      child: ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.file_download_outlined, size: 19),
                        title: Text('导出成绩', style: TextStyle(fontSize: 12.5)),
                      ),
                    ),
                  ],
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: scheme.outlineVariant.withValues(alpha: 0.72),
                      ),
                    ),
                    child: Icon(
                      Icons.more_horiz_rounded,
                      size: 20,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 9),
            _buildFilterRow(context, provider, scheme),
          ],
        ),
      );
    }

    return AppCard(
      padding: const EdgeInsets.fromLTRB(12, 11, 12, 10),
      radius: 18,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final showLabels = constraints.maxWidth >= 890;
          // 搜索框与右侧四张卡片同高（56），整行视觉平齐
          final search = SizedBox(
            height: showLabels ? 56 : 44,
            child: TextField(
              key: const ValueKey('student-search-field'),
              controller: _searchCtrl,
              focusNode: _searchFocus,
              onChanged: (value) => _onSearchChanged(provider, value),
              onSubmitted: (value) => _submitSearch(provider, value),
              style: const TextStyle(fontSize: 12.5),
              decoration: InputDecoration(
                hintText: '搜索姓名 / 学号 / 班级',
                prefixIcon: const Icon(Icons.search_rounded, size: 18),
                suffixIcon: provider.query.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close_rounded, size: 16),
                        onPressed: () => _clearSearch(provider),
                      ),
                contentPadding: const EdgeInsets.symmetric(vertical: 9),
              ),
            ),
          );
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Flexible(
                    flex: 3,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: search,
                    ),
                  ),
                  const Spacer(),
                  if (showLabels) ...[
                    _sortCard(context, provider, scheme),
                    const SizedBox(width: 8),
                    _importCard(context, scheme),
                    const SizedBox(width: 8),
                    _exportCard(context, scheme, provider),
                    const SizedBox(width: 8),
                    _newStudentCard(context, scheme),
                  ] else ...[
                    _sortButton(
                      context,
                      provider,
                      scheme,
                      height: 42,
                      iconOnly: true,
                    ),
                    const SizedBox(width: 8),
                    _importMenu(context, showLabel: false),
                    const SizedBox(width: 8),
                    _exportMenu(
                      context,
                      showLabel: false,
                      onExcel: () => _export(provider),
                      onCsv: () => _export(provider, excel: false),
                    ),
                    const SizedBox(width: 8),
                    Tooltip(
                      message: '新增学生',
                      child: FilledButton(
                        onPressed: () => showStudentForm(context),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(42, 42),
                          padding: EdgeInsets.zero,
                        ),
                        child: const Icon(Icons.add_rounded, size: 20),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 9),
              _buildFilterRow(context, provider, scheme),
            ],
          );
        },
      ),
    );
  }

  /// 工具栏卡片外壳：左侧图标块 + 右侧「小标题 / 大文字」，与统计卡同样的语言。
  Widget _toolbarCard({
    required BuildContext context,
    required IconData icon,
    required String caption,
    required String label,
    required Color color,
    bool chevron = false,
    bool emphasized = false,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: 148,
      height: 56,
      padding: const EdgeInsets.symmetric(horizontal: 11),
      decoration: BoxDecoration(
        color: color.withValues(alpha: emphasized ? 0.14 : 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: color.withValues(alpha: emphasized ? 0.40 : 0.18),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: color.withValues(alpha: emphasized ? 0.22 : 0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: color),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  caption,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10,
                    height: 1.1,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          height: 1.1,
                          fontWeight: FontWeight.w800,
                          color: color,
                        ),
                      ),
                    ),
                    if (chevron)
                      Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 15,
                        color: color,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sortCard(
    BuildContext context,
    StudentProvider provider,
    ColorScheme scheme,
  ) {
    return PopupMenuButton<SortMode>(
      tooltip: '排序方式：${provider.sort.label}',
      onSelected: provider.setSort,
      position: PopupMenuPosition.under,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      itemBuilder: (context) => [
        for (final mode in SortMode.values)
          PopupMenuItem(
            value: mode,
            child: Row(
              children: [
                Icon(
                  mode == provider.sort
                      ? Icons.check_rounded
                      : Icons.drag_handle_rounded,
                  size: 15,
                  color: mode == provider.sort
                      ? scheme.primary
                      : scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 8),
                Text(mode.label, style: const TextStyle(fontSize: 12.5)),
              ],
            ),
          ),
      ],
      child: _toolbarCard(
        context: context,
        icon: Icons.sort_rounded,
        caption: '排序方式',
        label: provider.sort.label,
        color: scheme.primary,
        chevron: true,
      ),
    );
  }

  /// 导入卡使用蓝色，与排序/新增的靛蓝、导出的绿色区分开。
  Color _importAccent(BuildContext context) {
    final accents = context.palette.navAccents;
    return accents.length > 4 ? accents[4] : Theme.of(context).colorScheme.primary;
  }

  Widget _importCard(BuildContext context, ColorScheme scheme) {
    return PopupMenuButton<String>(
      tooltip: '导入成绩',
      position: PopupMenuPosition.under,
      onSelected: (value) {
        switch (value) {
          case 'grid':
            showScoreGridDialog(context);
          case 'xlsx':
            showCsvImportDialog(context, filter: ImportFileFilter.xlsx);
          case 'csv':
            showCsvImportDialog(context, filter: ImportFileFilter.csv);
        }
      },
      itemBuilder: (context) => const [
        PopupMenuItem(
          value: 'grid',
          child: ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.grid_on_rounded, size: 18),
            title: Text('批量录入', style: TextStyle(fontSize: 12.5)),
            subtitle: Text(
              '在表格里逐格敲分数，不需要文件',
              style: TextStyle(fontSize: 11),
            ),
          ),
        ),
        PopupMenuItem(
          value: 'xlsx',
          child: ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.table_view_rounded, size: 18),
            title: Text('Excel 导入（.xlsx）', style: TextStyle(fontSize: 12.5)),
            subtitle: Text('自动跳过标题行，按课程名对齐列', style: TextStyle(fontSize: 11)),
          ),
        ),
        PopupMenuItem(
          value: 'csv',
          child: ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.description_outlined, size: 18),
            title: Text('CSV 导入（.csv）', style: TextStyle(fontSize: 12.5)),
            subtitle: Text('通用文本格式，列顺序与导出一致', style: TextStyle(fontSize: 11)),
          ),
        ),
      ],
      child: _toolbarCard(
        context: context,
        icon: Icons.upload_file_rounded,
        caption: '录入成绩',
        label: '导入成绩',
        color: _importAccent(context),
        chevron: true,
      ),
    );
  }

  Widget _exportCard(
    BuildContext context,
    ColorScheme scheme,
    StudentProvider provider,
  ) {
    final palette = context.palette;
    return PopupMenuButton<String>(
      tooltip: '导出成绩',
      position: PopupMenuPosition.under,
      onSelected: (value) {
        if (value == 'xlsx') _export(provider);
        if (value == 'csv') _export(provider, excel: false);
      },
      itemBuilder: (context) => const [
        PopupMenuItem(
          value: 'xlsx',
          child: ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.table_view_rounded, size: 18),
            title: Text('导出为 Excel（.xlsx）', style: TextStyle(fontSize: 12.5)),
            subtitle: Text('列宽已适配，打开即完整显示', style: TextStyle(fontSize: 11)),
          ),
        ),
        PopupMenuItem(
          value: 'csv',
          child: ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.description_outlined, size: 18),
            title: Text('导出为 CSV（.csv）', style: TextStyle(fontSize: 12.5)),
            subtitle: Text('通用文本格式；Excel 打开后需手动调整列宽', style: TextStyle(fontSize: 11)),
          ),
        ),
      ],
      child: _toolbarCard(
        context: context,
        icon: Icons.file_download_rounded,
        caption: '输出数据',
        label: '导出成绩',
        color: palette.success,
        chevron: true,
      ),
    );
  }

  Widget _newStudentCard(BuildContext context, ColorScheme scheme) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => showStudentForm(context),
        child: _toolbarCard(
          context: context,
          icon: Icons.add_rounded,
          caption: '添加学生',
          label: '新增学生',
          color: scheme.primary,
          emphasized: true,
        ),
      ),
    );
  }

  /// 导入成绩菜单：批量录入（键盘逐格录）与按格式区分的 Excel / CSV 导入。
  Widget _importMenu(BuildContext context, {required bool showLabel}) {
    final scheme = Theme.of(context).colorScheme;
    return PopupMenuButton<String>(
      tooltip: '导入成绩',
      position: PopupMenuPosition.under,
      onSelected: (value) {
        switch (value) {
          case 'grid':
            showScoreGridDialog(context);
          case 'xlsx':
            showCsvImportDialog(context, filter: ImportFileFilter.xlsx);
          case 'csv':
            showCsvImportDialog(context, filter: ImportFileFilter.csv);
        }
      },
      itemBuilder: (context) => const [
        PopupMenuItem(
          value: 'grid',
          child: ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.grid_on_rounded, size: 18),
            title: Text('批量录入', style: TextStyle(fontSize: 12.5)),
            subtitle: Text(
              '在表格里逐格敲分数，不需要文件',
              style: TextStyle(fontSize: 11),
            ),
          ),
        ),
        PopupMenuItem(
          value: 'xlsx',
          child: ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.table_view_rounded, size: 18),
            title: Text('Excel 导入（.xlsx）', style: TextStyle(fontSize: 12.5)),
            subtitle: Text('自动跳过标题行，按课程名对齐列', style: TextStyle(fontSize: 11)),
          ),
        ),
        PopupMenuItem(
          value: 'csv',
          child: ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.description_outlined, size: 18),
            title: Text('CSV 导入（.csv）', style: TextStyle(fontSize: 12.5)),
            subtitle: Text('通用文本格式，列顺序与导出一致', style: TextStyle(fontSize: 11)),
          ),
        ),
      ],
      child: showLabel
          ? Container(
              height: 42,
              width: _toolbarButtonWidth,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: scheme.outlineVariant.withValues(alpha: 0.7),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.upload_file_rounded,
                    size: 17,
                    color: scheme.onSurface,
                  ),
                  const SizedBox(width: 7),
                  Text(
                    '导入成绩',
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontFamilyFallback: AppTheme.fontFallback,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurface,
                    ),
                  ),
                  const SizedBox(width: 3),
                  Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 16,
                    color: scheme.onSurface,
                  ),
                ],
              ),
            )
          : Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: scheme.outlineVariant.withValues(alpha: 0.72),
                ),
              ),
              child: Icon(
                Icons.upload_file_rounded,
                size: 17,
                color: scheme.onSurfaceVariant,
              ),
            ),
    );
  }

  /// 导出菜单：Excel（默认，列宽合适不会被截断）与 CSV 两种格式。
  Widget _exportMenu(
    BuildContext context, {
    required bool showLabel,
    required VoidCallback onExcel,
    required VoidCallback onCsv,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return PopupMenuButton<String>(
      tooltip: '导出成绩',
      position: PopupMenuPosition.under,
      onSelected: (value) {
        if (value == 'xlsx') onExcel();
        if (value == 'csv') onCsv();
      },
      itemBuilder: (context) => const [
        PopupMenuItem(
          value: 'xlsx',
          child: ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.table_view_rounded, size: 18),
            title: Text('导出为 Excel（.xlsx）', style: TextStyle(fontSize: 12.5)),
            subtitle: Text('列宽已适配，打开即完整显示', style: TextStyle(fontSize: 11)),
          ),
        ),
        PopupMenuItem(
          value: 'csv',
          child: ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.description_outlined, size: 18),
            title: Text('导出为 CSV（.csv）', style: TextStyle(fontSize: 12.5)),
            subtitle: Text('通用文本格式；Excel 打开后需手动调整列宽', style: TextStyle(fontSize: 11)),
          ),
        ),
      ],
      child: showLabel
          ? Container(
              height: 42,
              width: _toolbarButtonWidth,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: scheme.outlineVariant.withValues(alpha: 0.7),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.file_download_rounded,
                    size: 17,
                    color: scheme.onSurface,
                  ),
                  const SizedBox(width: 7),
                  Text(
                    '导出成绩',
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontFamilyFallback: AppTheme.fontFallback,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurface,
                    ),
                  ),
                  const SizedBox(width: 3),
                  Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 16,
                    color: scheme.onSurface,
                  ),
                ],
              ),
            )
          : Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: scheme.outlineVariant.withValues(alpha: 0.72),
                ),
              ),
              child: Icon(
                Icons.file_download_rounded,
                size: 17,
                color: scheme.onSurfaceVariant,
              ),
            ),
    );
  }

  Widget _toolbarAction(
    BuildContext context, {
    required IconData icon,
    required String label,
    required bool showLabel,
    required VoidCallback onPressed,
  }) {
    final scheme = Theme.of(context).colorScheme;
    if (!showLabel) {
      return Tooltip(
        message: label,
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            onTap: onPressed,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: scheme.outlineVariant.withValues(alpha: 0.72),
                ),
              ),
              child: Icon(icon, size: 17, color: scheme.onSurfaceVariant),
            ),
          ),
        ),
      );
    }
    return OutlinedButton.icon(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 42),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        foregroundColor: scheme.onSurface,
        textStyle: const TextStyle(
          fontFamily: AppTheme.fontFamily,
          fontFamilyFallback: AppTheme.fontFallback,
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        side: BorderSide(
          color: scheme.outlineVariant.withValues(alpha: 0.7),
        ),
      ),
      icon: Icon(icon, size: 17),
      label: Text(label),
    );
  }

  Widget _sortButton(
    BuildContext context,
    StudentProvider provider,
    ColorScheme scheme, {
    required double height,
    bool iconOnly = false,
  }) {
    return PopupMenuButton<SortMode>(
      tooltip: '排序方式：${provider.sort.label}',
      onSelected: provider.setSort,
      position: PopupMenuPosition.under,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      itemBuilder: (context) => [
        for (final mode in SortMode.values)
          PopupMenuItem(
            value: mode,
            child: Row(
              children: [
                Icon(
                  mode == provider.sort
                      ? Icons.check_rounded
                      : Icons.drag_handle_rounded,
                  size: 15,
                  color: mode == provider.sort
                      ? scheme.primary
                      : scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 8),
                Text(mode.label, style: const TextStyle(fontSize: 12.5)),
              ],
            ),
          ),
      ],
      child: Container(
        height: height,
        width: iconOnly ? 44 : null,
        padding: EdgeInsets.symmetric(horizontal: iconOnly ? 0 : 14),
        decoration: BoxDecoration(
          color: Theme.of(context).cardTheme.color ?? scheme.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: scheme.outlineVariant.withValues(alpha: 0.7),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.sort_rounded, size: 17, color: scheme.onSurface),
            if (!iconOnly) ...[
              const SizedBox(width: 6),
              Text(
                provider.sort.label,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 16,
                color: scheme.onSurface,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildFilterRow(
    BuildContext context,
    StudentProvider provider,
    ColorScheme scheme,
  ) {
    final filters = StudentFilter.values;
    final width = MediaQuery.sizeOf(context).width;
    final showFilterIcons = width >= 620;
    final denseChips = width < 560;
    final chips = <Widget>[
      for (final filter in filters)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 1.5),
          child: _FilterChip(
            label: filter.label,
            count: provider.countOf(filter),
            selected: provider.filter == filter,
            showIcon: showFilterIcons,
            dense: denseChips,
            icon: switch (filter) {
              StudentFilter.excellent => Icons.workspace_premium_outlined,
              StudentFilter.pass => Icons.verified_outlined,
              StudentFilter.fail => Icons.error_outline_rounded,
              StudentFilter.risk => Icons.notifications_active_outlined,
              StudentFilter.all => Icons.grid_view_rounded,
            },
            color: switch (filter) {
              StudentFilter.excellent => context.palette.success,
              StudentFilter.pass => scheme.primary,
              StudentFilter.fail => context.palette.danger,
              StudentFilter.risk => context.palette.warning,
              StudentFilter.all => scheme.primary,
            },
            onTap: () => provider.setFilter(filter),
          ),
        ),
    ];

    if (context.isCompactLayout) {
      // 窄屏保持单行，并让五个标签均分整行宽度；极窄或大字体时
      // 标签内部由 FittedBox 等比缩小，不会换行或截断。
      return LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth >= 560) {
            return Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: chips,
            );
          }
          return Row(
            children: [for (final chip in chips) Expanded(child: chip)],
          );
        },
      );
    }

    final summary = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.tune_rounded, size: 14, color: scheme.onSurfaceVariant),
        const SizedBox(width: 5),
        Text(
          '及格线 ${provider.passingLine.toStringAsFixed(0)} 分',
          style: TextStyle(fontSize: 10.5, color: scheme.onSurfaceVariant),
        ),
        const SizedBox(width: 12),
        Container(
          width: 1,
          height: 14,
          color: scheme.outlineVariant.withValues(alpha: 0.8),
        ),
        const SizedBox(width: 12),
        Text(
          '共 ${provider.analyses.length} 人',
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            color: scheme.onSurfaceVariant,
          ),
        ),
      ],
    );

    return Row(
      children: [
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [...chips, const SizedBox(width: 2)]),
          ),
        ),
        if (MediaQuery.sizeOf(context).width >= 1080) ...[
          const SizedBox(width: 12),
          summary,
        ],
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 窄屏：学生卡片列表
  // ---------------------------------------------------------------------------

  Widget _buildCardList(
    BuildContext context,
    StudentProvider provider,
    ColorScheme scheme,
    List<StudentAnalysis> list,
  ) {
    if (list.isEmpty) {
      return EmptyState(
        icon: Icons.search_off_rounded,
        title: provider.query.isNotEmpty || provider.filter != StudentFilter.all
            ? '没有符合条件的学生'
            : '暂无学生数据',
        message:
            provider.query.isNotEmpty || provider.filter != StudentFilter.all
            ? '当前筛选条件：${provider.filter.label}'
                  '${provider.query.isEmpty ? '' : '，关键字“${provider.query}”'}'
            : '点击右下角按钮录入第一条记录',
        action: OutlinedButton.icon(
          onPressed: () {
            _clearSearch(provider);
            provider.setFilter(StudentFilter.all);
          },
          icon: const Icon(Icons.filter_alt_off_outlined, size: 16),
          label: const Text('清除筛选'),
        ),
      );
    }
    return ListView.builder(
      // 底部留出 FAB（56 + 16）与手势条的安全距离
      padding: const EdgeInsets.fromLTRB(0, 0, 0, 88),
      itemCount: list.length,
      itemBuilder: (context, index) {
        final item = list[index];
        return RepaintBoundary(
          child: Padding(
            padding: EdgeInsets.only(bottom: index == list.length - 1 ? 0 : 10),
            child: _StudentCard(
              item: item,
              courses: provider.courses,
              passingLine: provider.passingLine,
              onDetail: () => _openDetail(item),
              onReport: () => showReportCardDialog(context, analysis: item),
              onEdit: () => showStudentForm(context, initial: item),
              onDelete: () => _delete(provider, item),
            ),
          ),
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // 宽屏：表格
  // ---------------------------------------------------------------------------

  Widget _buildTable(
    BuildContext context,
    StudentProvider provider,
    ColorScheme scheme,
    List<StudentAnalysis> list,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // 内容区较窄时隐藏“各科成绩”列，保证表格不出现横向滚动
        final showCourses = constraints.maxWidth >= 880;
        return Column(
          children: [
            _buildTableHeader(context, scheme, showCourses),
            Divider(
              height: 1,
              color: scheme.outlineVariant.withValues(alpha: 0.55),
            ),
            Expanded(
              child: list.isEmpty
                  ? EmptyState(
                      icon: Icons.search_off_rounded,
                      title:
                          provider.query.isNotEmpty ||
                              provider.filter != StudentFilter.all
                          ? '没有符合条件的学生'
                          : '暂无学生数据',
                      message:
                          provider.query.isNotEmpty ||
                              provider.filter != StudentFilter.all
                          ? '当前筛选条件：${provider.filter.label}'
                                '${provider.query.isEmpty ? '' : '，关键字“${provider.query}”'}'
                          : '点击“新增学生”录入第一条记录',
                      action: OutlinedButton.icon(
                        onPressed: () {
                          _clearSearch(provider);
                          provider.setFilter(StudentFilter.all);
                        },
                        icon: const Icon(
                          Icons.filter_alt_off_outlined,
                          size: 16,
                        ),
                        label: const Text('清除筛选'),
                      ),
                    )
                  : ListView.separated(
                      padding: EdgeInsets.zero,
                      itemCount: list.length,
                      separatorBuilder: (_, __) => Divider(
                        height: 1,
                        color: scheme.outlineVariant.withValues(alpha: 0.45),
                      ),
                      itemBuilder: (context, index) => RepaintBoundary(
                        child: _StudentRow(
                          item: list[index],
                          showCourses: showCourses,
                          onDetail: () => _openDetail(list[index]),
                          onReport: () => showReportCardDialog(
                            context,
                            analysis: list[index],
                          ),
                          onEdit: () =>
                              showStudentForm(context, initial: list[index]),
                          onDelete: () => _delete(provider, list[index]),
                        ),
                      ),
                    ),
            ),
            Divider(
              height: 1,
              color: scheme.outlineVariant.withValues(alpha: 0.55),
            ),
            _buildFooter(
              context,
              provider,
              scheme,
              list.length,
              constraints.maxWidth,
            ),
          ],
        );
      },
    );
  }

  Widget _buildTableHeader(
    BuildContext context,
    ColorScheme scheme,
    bool showCourses,
  ) {
    final style = TextStyle(
      fontSize: 10.5,
      fontWeight: FontWeight.w800,
      color: scheme.onSurfaceVariant,
      letterSpacing: 0.45,
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Row(
        children: [
          SizedBox(width: 44, child: Text('排名', style: style)),
          const SizedBox(width: 8),
          Expanded(flex: 3, child: Text('学生信息', style: style)),
          if (showCourses)
            Expanded(flex: 4, child: Text('各科成绩（本次考试）', style: style)),
          SizedBox(
            width: 76,
            child: Text('平均分', style: style, textAlign: TextAlign.center),
          ),
          SizedBox(
            width: 52,
            child: Text('等级', style: style, textAlign: TextAlign.center),
          ),
          SizedBox(
            width: 86,
            child: Text('趋势', style: style, textAlign: TextAlign.center),
          ),
          SizedBox(
            width: 104,
            child: Text('预警', style: style, textAlign: TextAlign.center),
          ),
          SizedBox(
            width: 122,
            child: Text('操作', style: style, textAlign: TextAlign.right),
          ),
        ],
      ),
    );
  }

  Widget _buildFooter(
    BuildContext context,
    StudentProvider provider,
    ColorScheme scheme,
    int shown,
    double contentWidth,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(20)),
      ),
      child: Row(
        children: [
          Icon(
            Icons.info_outline_rounded,
            size: 14,
            color: scheme.onSurfaceVariant,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              '当前显示 $shown 人 / 共 ${provider.analyses.length} 人 · '
              '班级平均分 ${provider.stats.average.toStringAsFixed(2)} · '
              '及格率 ${provider.stats.passRate.toStringAsFixed(1)}%',
              style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          // 用内容区宽度而不是窗口宽度判断，避免侧栏占位后提示被挤压。
          if (contentWidth >= 1200)
            Text(
              '提示：Ctrl+N 新增学生，Ctrl+F 定位搜索，F5 刷新数据',
              style: TextStyle(
                fontSize: 10.5,
                color: scheme.onSurfaceVariant.withValues(alpha: 0.8),
              ),
            ),
        ],
      ),
    );
  }
}

/// 筛选标签（点击区域 44dp，满足移动端可点击下限）。
class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.count,
    required this.selected,
    required this.color,
    required this.icon,
    required this.onTap,
    this.showIcon = true,
    this.dense = false,
  });

  final String label;
  final int count;
  final bool selected;
  final Color color;
  final IconData icon;
  final VoidCallback onTap;
  final bool showIcon;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final selectedForeground =
        ThemeData.estimateBrightnessForColor(color) == Brightness.dark
        ? Colors.white
        : context.palette.ink;
    return Material(
      color: selected ? color : Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          constraints: const BoxConstraints(
            minHeight: AppBreakpoints.minTapTarget,
          ),
          padding: EdgeInsets.symmetric(
            horizontal: dense ? 6 : (showIcon ? 12 : 10),
            vertical: dense ? 6 : 8,
          ),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (showIcon) ...[
                    Icon(
                      icon,
                      size: 14,
                      color: selected
                          ? selectedForeground
                          : scheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 6),
                  ],
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: dense ? 10.8 : 11.5,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                      color: selected ? selectedForeground : scheme.onSurface,
                    ),
                  ),
                  SizedBox(width: dense ? 3 : 5),
                  Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: dense ? 3 : 5,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: selected
                          ? selectedForeground.withValues(alpha: 0.16)
                          : scheme.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Text(
                      '$count',
                      style: TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: dense ? 8.5 : 9,
                        fontWeight: FontWeight.w800,
                        color: selected
                            ? selectedForeground
                            : scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 移动端学生卡片：姓名 / 学号 / 均分 / 等级 / 预警 + 操作。
class _StudentCard extends StatelessWidget {
  const _StudentCard({
    required this.item,
    required this.courses,
    required this.passingLine,
    required this.onDetail,
    required this.onReport,
    required this.onEdit,
    required this.onDelete,
  });

  final StudentAnalysis item;
  final List<Course> courses;
  final double passingLine;
  final VoidCallback onDetail;
  final VoidCallback onReport;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final compact = MediaQuery.sizeOf(context).width < 420;
    final scoreEntries = <({String name, double? score})>[
      for (final course in courses)
        (
          name: _shortCourseName(course.name),
          score: item.currentScores[course.id],
        ),
    ];
    return Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.72),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.07),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      // 内层 Material 让点击水波纹绘制在卡片背景之上
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onDetail,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(13, 13, 9, 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _rankBadge(context, item.rank),
                    const SizedBox(width: 9),
                    Container(
                      width: 40,
                      height: 40,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            scheme.primary.withValues(alpha: 0.17),
                            scheme.secondary.withValues(alpha: 0.07),
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: scheme.primary.withValues(alpha: 0.10),
                        ),
                      ),
                      child: Text(
                        item.student.name.isEmpty
                            ? '?'
                            : item.student.name.substring(0, 1),
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: scheme.primary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.student.name,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.1,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${item.student.studentNo} · ${item.student.age} 岁',
                            style: TextStyle(
                              fontSize: 10,
                              color: scheme.onSurfaceVariant,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    GradeBadge(grade: item.grade, size: 32),
                  ],
                ),
                const SizedBox(height: 11),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '平均分',
                          style: TextStyle(
                            fontSize: 9.5,
                            color: scheme.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          item.average.toStringAsFixed(2),
                          style: TextStyle(
                            fontFamily: 'Manrope',
                            fontSize: 20,
                            height: 1,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.5,
                            color: item.passed
                                ? scheme.onSurface
                                : scheme.error,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 5,
                        children: [
                          RiskChip(
                            level: item.risk.level,
                            score: item.risk.score,
                            compact: true,
                          ),
                          TrendTag(
                            direction: item.trend.direction,
                            label: item.trend.label,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 9),
                Wrap(
                  spacing: 6,
                  runSpacing: 5,
                  children: [
                    for (final entry in scoreEntries)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: entry.score == null
                              ? scheme.surfaceContainerHighest.withValues(
                                  alpha: 0.45,
                                )
                              : entry.score! >= passingLine
                              ? scheme.primary.withValues(alpha: 0.055)
                              : scheme.error.withValues(alpha: 0.06),
                          borderRadius: BorderRadius.circular(7),
                          border: Border.all(
                            color: entry.score == null
                                ? scheme.outlineVariant
                                : entry.score! >= passingLine
                                ? scheme.primary.withValues(alpha: 0.10)
                                : scheme.error.withValues(alpha: 0.12),
                          ),
                        ),
                        child: Text(
                          entry.score == null
                              ? '${entry.name} —'
                              : '${entry.name} ${entry.score!.toStringAsFixed(1)}',
                          style: TextStyle(
                            fontFamily: 'Manrope',
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: entry.score == null
                                ? scheme.onSurfaceVariant
                                : entry.score! >= passingLine
                                ? scheme.onSurface
                                : scheme.error,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    TextButton.icon(
                      onPressed: onDetail,
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        minimumSize: const Size(0, 44),
                      ),
                      icon: const Icon(Icons.arrow_forward_rounded, size: 14),
                      label: const Text('查看详情'),
                    ),
                    const Spacer(),
                    AppIconAction(
                      icon: Icons.assignment_ind_outlined,
                      tooltip: '成绩单',
                      color: scheme.primary,
                      onPressed: onReport,
                    ),
                    if (compact)
                      PopupMenuButton<String>(
                        tooltip: '更多操作',
                        icon: Icon(
                          Icons.more_horiz_rounded,
                          size: 20,
                          color: scheme.onSurfaceVariant,
                        ),
                        onSelected: (value) {
                          if (value == 'detail') onDetail();
                          if (value == 'edit') onEdit();
                          if (value == 'delete') onDelete();
                        },
                        itemBuilder: (context) => const [
                          PopupMenuItem(
                            value: 'detail',
                            child: ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(
                                Icons.visibility_outlined,
                                size: 19,
                              ),
                              title: Text(
                                '查看详情',
                                style: TextStyle(fontSize: 12.5),
                              ),
                            ),
                          ),
                          PopupMenuItem(
                            value: 'edit',
                            child: ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(Icons.edit_outlined, size: 19),
                              title: Text(
                                '编辑',
                                style: TextStyle(fontSize: 12.5),
                              ),
                            ),
                          ),
                          PopupMenuItem(
                            value: 'delete',
                            child: ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(
                                Icons.delete_outline_rounded,
                                size: 19,
                              ),
                              title: Text(
                                '删除',
                                style: TextStyle(fontSize: 12.5),
                              ),
                            ),
                          ),
                        ],
                      )
                    else ...[
                      AppIconAction(
                        icon: Icons.edit_outlined,
                        tooltip: '编辑',
                        onPressed: onEdit,
                      ),
                      AppIconAction(
                        icon: Icons.delete_outline_rounded,
                        tooltip: '删除',
                        color: scheme.error,
                        onPressed: onDelete,
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _rankBadge(BuildContext context, int rank) {
    final color = rank == 1
        ? const Color(0xFFE5A12E)
        : rank == 2
        ? const Color(0xFF8E9AAF)
        : rank == 3
        ? const Color(0xFFB9855C)
        : null;
    if (color == null) {
      return Container(
        width: 26,
        height: 26,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Theme.of(context).colorScheme.surfaceContainerLow,
        ),
        child: Text(
          '$rank',
          style: TextStyle(
            fontFamily: 'Manrope',
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }
    return Container(
      width: 27,
      height: 27,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            color.withValues(alpha: 0.95),
            color.withValues(alpha: 0.62),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.26),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Text(
        '$rank',
        style: const TextStyle(
          fontFamily: 'Manrope',
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: Colors.white,
        ),
      ),
    );
  }
}

/// 桌面端表格行。
class _StudentRow extends StatefulWidget {
  const _StudentRow({
    required this.item,
    required this.onDetail,
    required this.onReport,
    required this.onEdit,
    required this.onDelete,
    this.showCourses = true,
  });

  final StudentAnalysis item;
  final bool showCourses;
  final VoidCallback onDetail;
  final VoidCallback onReport;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  State<_StudentRow> createState() => _StudentRowState();
}

class _StudentRowState extends State<_StudentRow> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final provider = context.watch<StudentProvider>();
    final item = widget.item;
    final scores = <({String name, double? score})>[
      for (final course in provider.courses)
        (
          name: _shortCourseName(course.name),
          score: item.currentScores[course.id],
        ),
    ];

    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        // 整行单击即查看详情；编辑、删除等操作仍由行尾按钮处理
        onTap: widget.onDetail,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          color: _hover
              ? scheme.primary.withValues(alpha: 0.035)
              : Colors.transparent,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              SizedBox(width: 44, child: _rankBadge(item.rank)),
              const SizedBox(width: 8),
              Expanded(
                flex: 3,
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            scheme.primary.withValues(alpha: 0.16),
                            scheme.secondary.withValues(alpha: 0.07),
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: scheme.primary.withValues(alpha: 0.10),
                        ),
                      ),
                      child: Text(
                        item.student.name.isEmpty
                            ? '?'
                            : item.student.name.substring(0, 1),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: scheme.primary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.student.name,
                            style: const TextStyle(
                              fontSize: 12.8,
                              fontWeight: FontWeight.w700,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 1),
                          Text(
                            '${item.student.studentNo} · ${item.student.age} 岁',
                            style: TextStyle(
                              fontSize: 10.2,
                              color: scheme.onSurfaceVariant,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (widget.showCourses)
                Expanded(
                  flex: 4,
                  child: Row(
                    children: [
                      for (final entry in scores)
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(right: 4),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  entry.name,
                                  style: TextStyle(
                                    fontSize: 9,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  entry.score?.toStringAsFixed(1) ?? '—',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: entry.score == null
                                        ? scheme.onSurfaceVariant
                                        : entry.score! >= provider.passingLine
                                        ? scheme.onSurface
                                        : scheme.error,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              SizedBox(
                width: 76,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      item.average.toStringAsFixed(2),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: SizedBox(
                        width: 44,
                        height: 3,
                        child: LinearProgressIndicator(
                          value: (item.average / 100).clamp(0.0, 1.0),
                          backgroundColor: scheme.surfaceContainerHigh,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            AppTheme.gradeColor(item.grade),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(
                width: 52,
                child: Center(child: GradeBadge(grade: item.grade, size: 26)),
              ),
              SizedBox(
                width: 86,
                child: Center(
                  child: Column(
                    children: [
                      Sparkline(
                        values: item.trend.history,
                        color: item.trend.direction >= 0
                            ? context.palette.success
                            : context.palette.danger,
                        width: 68,
                        height: 18,
                      ),
                      Text(
                        '${item.trend.slope >= 0 ? '+' : ''}${item.trend.slope.toStringAsFixed(1)}',
                        style: TextStyle(
                          fontSize: 9,
                          color: item.trend.direction >= 0
                              ? context.palette.success
                              : context.palette.danger,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(
                width: 104,
                child: Center(
                  child: RiskChip(
                    level: item.risk.level,
                    score: item.risk.score,
                    compact: true,
                  ),
                ),
              ),
              SizedBox(
                width: 122,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    _rowAction(
                      Icons.assignment_ind_outlined,
                      '成绩单',
                      scheme.primary,
                      widget.onReport,
                    ),
                    _rowAction(
                      Icons.edit_outlined,
                      '编辑',
                      scheme.onSurfaceVariant,
                      widget.onEdit,
                    ),
                    _rowAction(
                      Icons.delete_outline_rounded,
                      '删除',
                      scheme.error,
                      widget.onDelete,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _rowAction(
    IconData icon,
    String tooltip,
    Color color,
    VoidCallback onTap,
  ) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(9),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(9),
          child: SizedBox(
            // 4 个操作 × 40 = 160，正好等于操作列宽；比原 34 更接近 44dp 触控下限。
            width: 40,
            height: 40,
            child: Icon(icon, size: 17, color: color.withValues(alpha: 0.86)),
          ),
        ),
      ),
    );
  }

  Widget _rankBadge(int rank) {
    final color = rank == 1
        ? const Color(0xFFE5A12E)
        : rank == 2
        ? const Color(0xFF8E9AAF)
        : rank == 3
        ? const Color(0xFFB9855C)
        : null;
    if (color == null) {
      return Center(
        child: Container(
          width: 26,
          height: 26,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Theme.of(context).colorScheme.surfaceContainerLow,
          ),
          child: Text(
            '$rank',
            style: TextStyle(
              fontFamily: 'Manrope',
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }
    return Center(
      child: Container(
        width: 27,
        height: 27,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              color.withValues(alpha: 0.95),
              color.withValues(alpha: 0.62),
            ],
          ),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: 0.28),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Text(
          '$rank',
          style: const TextStyle(
            fontFamily: 'Manrope',
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}
